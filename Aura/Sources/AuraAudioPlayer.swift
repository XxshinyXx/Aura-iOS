import Foundation
import AVFoundation
import MediaPlayer
import UIKit
import Combine

@MainActor
final class AuraAudioPlayer: ObservableObject {
    @Published var currentTrack: Track?
    @Published var queue: [Track] = []
    @Published var queueIndex: Int = -1
    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var positionMs: Int64 = 0
    @Published var durationMs: Int64 = 0
    @Published var shuffle: Bool = false
    @Published var repeatMode: RepeatMode = .off
    @Published var playbackSpeed: Float = 1.0
    @Published var sleepRemainingSec: Int = 0
    @Published var errorMessage: String?

    var onTrackStarted: ((Track) -> Void)?
    var onJamHostSync: ((Track?, [Track], Bool, Int64) -> Void)?

    private let api: AuraApiClient
    private let store: AuraStore
    private let player = AVPlayer()
    private var endObserver: NSObjectProtocol?
    private var failObserver: NSObjectProtocol?
    private var statusCancellable: AnyCancellable?
    private var tickerTask: Task<Void, Never>?
    private var sleepTask: Task<Void, Never>?
    private var playTask: Task<Void, Never>?
    private var currentArtImage: UIImage?
    private var retryCount = 0
    private var pendingSeekMs: Int64 = 0
    private var lastResolvedUrl = ""

    init(api: AuraApiClient, store: AuraStore) {
        self.api = api
        self.store = store
        setupAudioSession()
        setupRemoteCommands()
        startTicker()
    }

    private func setupAudioSession() {
        do {
            let sess = AVAudioSession.sharedInstance()
            try sess.setCategory(.playback, mode: .default, options: [])
            try sess.setActive(true)
        } catch {}
    }

    private func setupRemoteCommands() {
        let cc = MPRemoteCommandCenter.shared()
        cc.playCommand.isEnabled = true
        cc.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        cc.pauseCommand.isEnabled = true
        cc.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        cc.togglePlayPauseCommand.isEnabled = true
        cc.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        cc.nextTrackCommand.isEnabled = true
        cc.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.next() }
            return .success
        }
        cc.previousTrackCommand.isEnabled = true
        cc.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.previous() }
            return .success
        }
        cc.changePlaybackPositionCommand.isEnabled = true
        cc.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let posEv = event as? MPChangePlaybackPositionCommandEvent {
                Task { @MainActor in self?.seekTo(ms: Int64(posEv.positionTime * 1000.0)) }
            }
            return .success
        }
    }

    private func startTicker() {
        tickerTask?.cancel()
        tickerTask = Task { [weak self] in
            while !Task.isCancelled {
                if let self = self, let item = self.player.currentItem {
                    let curSec = CMTimeGetSeconds(self.player.currentTime())
                    let durSec = CMTimeGetSeconds(item.duration)
                    if curSec.isFinite && curSec >= 0 {
                        self.positionMs = Int64(curSec * 1000.0)
                    }
                    if durSec.isFinite && durSec > 0 {
                        self.durationMs = Int64(durSec * 1000.0)
                    }
                    let playingNow = (self.player.timeControlStatus == .playing)
                    if self.isBuffering && playingNow {
                        self.isBuffering = false
                    }
                }
                try? await Task.sleep(nanoseconds: 80_000_000)
            }
        }
    }

    func playTrack(index: Int, newQueue: [Track]? = nil) {
        let targetQueue = newQueue ?? queue
        guard !targetQueue.isEmpty, targetQueue.indices.contains(index) else { return }

        let track = targetQueue[index]
        currentTrack = track
        queue = targetQueue
        queueIndex = index
        isBuffering = true
        isPlaying = false
        positionMs = 0
        durationMs = Int64(max(0, track.duration)) * 1000
        errorMessage = nil

        store.recordRecentlyPlayed(track)
        loadArtworkAndNowPlaying(track)
        onTrackStarted?(track)

        playTask?.cancel()
        playTask = Task { [weak self] in
            guard let self = self else { return }
            self.retryCount = 0
            let urlStr = await self.resolvePlayableUrl(track: track, fresh: false)
            if Task.isCancelled { return }
            guard !urlStr.isEmpty else {
                self.isBuffering = false
                self.errorMessage = self.store.isGerman() ? "Stream konnte nicht geladen werden" : "Failed to load stream"
                return
            }
            if !urlStr.hasPrefix("/") && self.queue.indices.contains(index) {
                self.queue[index].streamUrl = urlStr
            }
            self.startPlayer(urlString: urlStr)
            self.prefetchUpcoming(index: index, queue: self.queue)
            Task.detached { [api = self.api] in
                await api.recordPlay(track: track)
                await api.updateActivity(track: track, playing: true)
            }
            self.syncJamIfHost()
        }
    }

    func playFromExternalTrack(_ track: Track) {
        playTrack(index: 0, newQueue: [track])
    }

    private func prefetchUpcoming(index: Int, queue: [Track]) {
        var ytUrls: [String] = []
        var nextNonYt: Track?
        for offset in 1...2 {
            let idx = index + offset
            guard queue.indices.contains(idx) else { continue }
            let nxt = queue[idx]
            if nxt.targetUrl.contains("youtube.com") || nxt.targetUrl.contains("youtu.be") {
                ytUrls.append(nxt.targetUrl)
            } else if offset == 1 && !isReusableStreamUrl(nxt.streamUrl) {
                nextNonYt = nxt
            }
        }
        if !ytUrls.isEmpty {
            Task.detached { [api = self.api] in await api.prefetchYoutube(urls: ytUrls) }
        }
        if let tr = nextNonYt {
            Task.detached { [api = self.api] in _ = await api.resolveStream(track: tr, fresh: false) }
        }
    }

    private func resolvePlayableUrl(track: Track, fresh: Bool) async -> String {
        let offline = store.offlineFileURL(forKey: track.uniqueKey())
        if store.isTrackOffline(track.uniqueKey()) {
            return offline.path
        }
        let norm = normalizeStreamUrl(track.streamUrl)
        if !fresh && isReusableStreamUrl(norm) {
            return norm
        }
        return await api.resolveStream(track: track, fresh: fresh)
    }

    private func normalizeStreamUrl(_ raw: String) -> String {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = t.range(of: "/cache/"), t.hasPrefix("http"), t.hasSuffix(".m4a") {
            let filePart = String(t[range.lowerBound...])
            return "https://hausdurchsuchung.online\(filePart)"
        }
        return t
    }

    private func isReusableStreamUrl(_ raw: String) -> Bool {
        let u = normalizeStreamUrl(raw)
        if u.hasPrefix("https://hausdurchsuchung.online/cache/") { return true }
        if u.hasPrefix("https://hausdurchsuchung.online/api/audio?"),
           let comps = URLComponents(string: u),
           let expStr = comps.queryItems?.first(where: { $0.name == "exp" })?.value,
           let sigStr = comps.queryItems?.first(where: { $0.name == "sig" })?.value,
           let exp = Int64(expStr), !sigStr.isEmpty {
            return exp > Int64(Date().timeIntervalSince1970) + 120
        }
        return false
    }

    private func startPlayer(urlString: String) {
        lastResolvedUrl = urlString
        clearObservers()
        setupAudioSession()

        let itemURL: URL
        if urlString.hasPrefix("/") {
            itemURL = URL(fileURLWithPath: urlString)
        } else if let u = URL(string: urlString) {
            itemURL = u
        } else {
            isBuffering = false
            return
        }

        let asset = AVURLAsset(url: itemURL)
        let item = AVPlayerItem(asset: asset)
        player.replaceCurrentItem(with: item)

        endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handlePlaybackCompleted() }
        }
        failObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.handlePlaybackError() }
        }
        statusCancellable = item.publisher(for: \.status)
            .receive(on: RunLoop.main)
            .sink { [weak self] st in
                guard let self = self else { return }
                if st == .readyToPlay {
                    if self.pendingSeekMs > 0 {
                        let t = CMTime(seconds: Double(self.pendingSeekMs) / 1000.0, preferredTimescale: 1000)
                        self.player.seek(to: t)
                        self.pendingSeekMs = 0
                    }
                    self.player.play()
                    self.player.rate = self.playbackSpeed
                    self.isPlaying = true
                    self.isBuffering = false
                    let d = CMTimeGetSeconds(item.duration)
                    if d.isFinite && d > 0 { self.durationMs = Int64(d * 1000.0) }
                    self.updateNowPlayingInfo()
                    self.syncJamIfHost()
                } else if st == .failed {
                    self.handlePlaybackError()
                }
            }

        player.play()
        player.rate = playbackSpeed
        isPlaying = true
        updateNowPlayingInfo()
    }

    private func clearObservers() {
        if let o = endObserver { NotificationCenter.default.removeObserver(o); endObserver = nil }
        if let o = failObserver { NotificationCenter.default.removeObserver(o); failObserver = nil }
        statusCancellable?.cancel()
        statusCancellable = nil
    }

    private func handlePlaybackCompleted() {
        if repeatMode == .one {
            player.seek(to: .zero)
            player.play()
            player.rate = playbackSpeed
            isPlaying = true
            updateNowPlayingInfo()
            syncJamIfHost()
            return
        }
        isPlaying = false
        if !skipInternal(delta: 1, manual: false) {
            updateNowPlayingInfo()
        }
    }

    private func handlePlaybackError() {
        guard let tr = currentTrack else { return }
        if retryCount < 1 {
            retryCount += 1
            Task { [weak self] in
                guard let self = self else { return }
                try? await Task.sleep(nanoseconds: 350_000_000)
                let freshUrl = await self.resolvePlayableUrl(track: tr, fresh: true)
                if !freshUrl.isEmpty {
                    self.startPlayer(urlString: freshUrl)
                } else {
                    self.isPlaying = false
                    self.isBuffering = false
                    self.errorMessage = "Audio playback error"
                }
            }
        } else {
            isPlaying = false
            isBuffering = false
            errorMessage = "Audio playback error"
        }
    }

    func togglePlayPause() {
        guard currentTrack != nil else { return }
        if isPlaying { pause() } else { resume() }
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlayingInfo()
        let tr = currentTrack
        Task.detached { [api = self.api] in await api.updateActivity(track: tr, playing: false) }
        syncJamIfHost()
    }

    func resume() {
        if player.currentItem == nil, let tr = currentTrack {
            playTrack(index: max(0, queueIndex), newQueue: queue.isEmpty ? [tr] : queue)
            return
        }
        setupAudioSession()
        player.play()
        player.rate = playbackSpeed
        isPlaying = true
        updateNowPlayingInfo()
        let tr = currentTrack
        Task.detached { [api = self.api] in await api.updateActivity(track: tr, playing: true) }
        syncJamIfHost()
    }

    func seekTo(ms: Int64) {
        let clamped = max(0, ms)
        let cm = CMTime(seconds: Double(clamped) / 1000.0, preferredTimescale: 1000)
        player.seek(to: cm, toleranceBefore: .zero, toleranceAfter: .zero)
        positionMs = clamped
        updateNowPlayingInfo()
        syncJamIfHost()
    }

    func seekRelative(deltaMs: Int64) {
        let target = max(0, min(max(1, durationMs), positionMs + deltaMs))
        seekTo(ms: target)
    }

    func next() { _ = skipInternal(delta: 1, manual: true) }

    func previous() {
        if positionMs > 3000 {
            seekTo(ms: 0)
            return
        }
        _ = skipInternal(delta: -1, manual: true)
    }

    private func skipInternal(delta: Int, manual: Bool) -> Bool {
        guard !queue.isEmpty else { return false }
        let len = queue.count
        let nextIdx: Int
        if delta > 0 {
            if !manual && repeatMode == .one && queue.indices.contains(queueIndex) {
                nextIdx = queueIndex
            } else if shuffle && len > 1 {
                var r = Int.random(in: 0..<len)
                if r == queueIndex { r = (queueIndex + 1) % len }
                nextIdx = r
            } else if queueIndex < len - 1 {
                nextIdx = queueIndex + 1
            } else if repeatMode == .all {
                nextIdx = 0
            } else {
                return false
            }
        } else {
            if queueIndex > 0 { nextIdx = queueIndex - 1 }
            else if repeatMode == .all { nextIdx = len - 1 }
            else { return false }
        }
        playTrack(index: nextIdx, newQueue: queue)
        return true
    }

    func toggleShuffle() { shuffle.toggle() }

    func cycleRepeatMode() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func setSpeed(_ speed: Float) {
        playbackSpeed = min(1.5, max(0.75, speed))
        if isPlaying { player.rate = playbackSpeed }
        updateNowPlayingInfo()
    }

    func setSleepTimer(minutes: Int) {
        sleepTask?.cancel()
        guard minutes > 0 else {
            sleepRemainingSec = 0
            return
        }
        sleepRemainingSec = minutes * 60
        sleepTask = Task { [weak self] in
            while !Task.isCancelled, let self = self, self.sleepRemainingSec > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                self.sleepRemainingSec -= 1
            }
            if !Task.isCancelled, let self = self, self.sleepRemainingSec <= 0 {
                self.pause()
                self.sleepRemainingSec = 0
            }
        }
    }

    func addTrackToQueueNext(_ track: Track) {
        if queue.isEmpty {
            playTrack(index: 0, newQueue: [track])
            return
        }
        let insertIdx = min(queue.count, max(0, queueIndex + 1))
        queue.insert(track, at: insertIdx)
    }

    func applyJamRemoteState(track: Track?, jamQueue: [Track], playing: Bool, posMs: Int64) {
        let sameTrack = (track != nil && currentTrack != nil && track?.uniqueKey() == currentTrack?.uniqueKey())
        if !sameTrack, let tr = track {
            let idx = jamQueue.firstIndex(where: { $0.uniqueKey() == tr.uniqueKey() })
            let useQ = idx != nil ? jamQueue : ([tr] + jamQueue)
            pendingSeekMs = posMs
            playTrack(index: idx ?? 0, newQueue: useQ)
            return
        }
        if abs(positionMs - posMs) > 3500 {
            seekTo(ms: posMs)
        }
        if playing && !isPlaying { resume() }
        else if !playing && isPlaying { pause() }
    }

    private func syncJamIfHost() {
        onJamHostSync?(currentTrack, queue, isPlaying, positionMs)
    }

    private func loadArtworkAndNowPlaying(_ track: Track) {
        currentArtImage = nil
        updateNowPlayingInfo()
        guard let url = URL(string: track.cover), track.cover.hasPrefix("http") else { return }
        let key = track.uniqueKey()
        Task.detached { [weak self] in
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let img = UIImage(data: data) else { return }
            await MainActor.run {
                guard let self = self, self.currentTrack?.uniqueKey() == key else { return }
                self.currentArtImage = img
                self.updateNowPlayingInfo()
            }
        }
    }

    private func updateNowPlayingInfo() {
        guard let tr = currentTrack else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: tr.title.isEmpty ? "Aura" : tr.title,
            MPMediaItemPropertyArtist: tr.artist.isEmpty ? "Aura" : tr.artist,
            MPMediaItemPropertyAlbumTitle: "Aura",
            MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(positionMs) / 1000.0,
            MPMediaItemPropertyPlaybackDuration: Double(max(0, durationMs)) / 1000.0,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(playbackSpeed) : 0.0
        ]
        if let img = currentArtImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: img.size) { _ in img }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
