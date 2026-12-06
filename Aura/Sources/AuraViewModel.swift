import Foundation
import SwiftUI

enum AuraSubRoute: Equatable {
    case none
    case artist(name: String, browseId: String)
    case album(browseId: String, titleHint: String, coverHint: String)
    case playlistDetail(playlistId: String)
    case likesDetail
    case offlineDetail
    case chat(friend: FriendItem)

    static func == (lhs: AuraSubRoute, rhs: AuraSubRoute) -> Bool {
        switch (lhs, rhs) {
        case (.none, .none), (.likesDetail, .likesDetail), (.offlineDetail, .offlineDetail): return true
        case let (.artist(a1, b1), .artist(a2, b2)): return a1 == a2 && b1 == b2
        case let (.album(b1, _, _), .album(b2, _, _)): return b1 == b2
        case let (.playlistDetail(p1), .playlistDetail(p2)): return p1 == p2
        case let (.chat(f1), .chat(f2)): return f1.id == f2.id
        default: return false
        }
    }
}

@MainActor
final class AuraViewModel: ObservableObject {
    let store = AuraStore()
    let api: AuraApiClient
    let audio: AuraAudioPlayer

    @Published var selectedTab: NavTab = .home
    @Published var subRoute: AuraSubRoute = .none
    @Published var isGerman: Bool
    @Published var accentHex: String
    @Published var user: UserProfile?
    @Published var authToken: String

    @Published var isHomeLoading = true
    @Published var forYouTracks: [Track] = []
    @Published var chartTracks: [Track] = []
    @Published var topArtists: [HomeArtist] = []
    @Published var recentlyPlayed: [Track] = []

    @Published var searchQuery = ""
    @Published var searchFilter: SearchFilter = .all
    @Published var isSearching = false
    @Published var searchResults: [Track] = []
    @Published var searchArtistPreviews: [ArtistPreview] = []
    @Published var searchSuggestions: [String] = []
    @Published var searchHistory: [String] = []

    @Published var likes: [Track] = []
    @Published var playlists: [UserPlaylist] = []
    @Published var offlineTracks: [Track] = []
    @Published var offlineKeys: Set<String> = []
    @Published var downloadingKeys: Set<String> = []

    @Published var artistProfile: ArtistProfile?
    @Published var isArtistLoading = false
    @Published var albumData: AlbumData?
    @Published var isAlbumLoading = false

    @Published var friends: [FriendItem] = []
    @Published var incomingRequests: [FriendItem] = []
    @Published var isFriendsLoading = false
    @Published var chatMessages: [ChatMessage] = []
    @Published var activeJam: JamState?

    @Published var lyricsLines: [LyricLine] = []
    @Published var lyricsSynced = false
    @Published var lyricsLoading = false
    @Published var lyricsOffsetSec: Double = 0
    @Published var lyricsAutoMode = false
    @Published var lyricsTrackKey = ""

    @Published var showFullPlayer = false
    @Published var fullPlayerLyricsMode = false
    @Published var showCarMode = false
    @Published var showStudioSheet = false
    @Published var showQueueSheet = false
    @Published var showAuthSheet = false
    @Published var showProfileSheet = false
    @Published var showImportDialog = false
    @Published var showNewPlaylistDialog = false
    @Published var trackForPlaylistSheet: Track?
    @Published var trackForShareSheet: Track?
    @Published var selectedFriendModal: FriendItem?
    @Published var toastMessage: String?

    private var suggestTask: Task<Void, Never>?
    private var chatPollTask: Task<Void, Never>?
    private var jamPollTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    init() {
        let client = AuraApiClient(store: store)
        self.api = client
        self.audio = AuraAudioPlayer(api: client, store: store)

        self.isGerman = store.isGerman()
        self.accentHex = store.getAccentHex()
        self.user = store.getUser()
        self.authToken = store.getAuthToken()
        self.likes = store.getLikes()
        self.playlists = store.getPlaylists()
        self.recentlyPlayed = store.getRecentlyPlayed()
        self.searchHistory = store.getSearchHistory()
        let off = store.getOfflineTracks()
        self.offlineTracks = off
        self.offlineKeys = Set(off.map { $0.uniqueKey() }.filter { store.isTrackOffline($0) })

        audio.onTrackStarted = { [weak self] tr in
            guard let self = self else { return }
            self.recentlyPlayed = self.store.getRecentlyPlayed()
            self.loadLyricsForTrack(tr)
        }
        audio.onJamHostSync = { [weak self] tr, q, playing, pos in
            guard let self = self, let jam = self.activeJam, let me = self.user, jam.hostId == me.id else { return }
            Task.detached { [api = self.api] in
                await api.updateJamState(code: jam.code, track: tr, queue: q, isPlaying: playing, positionMs: pos)
            }
        }
        bootstrap()
    }

    var strings: S { S(de: isGerman) }
    var accentColor: Color { AuraPalette.color(fromHex: accentHex) }

    private func bootstrap() {
        Task {
            if !store.getAuthToken().isEmpty {
                let me = await api.getMe()
                if me.ok, let u = me.user {
                    store.setUser(u)
                    store.setLikes(me.likes)
                    store.setPlaylists(me.playlists)
                    if u.themeColor.hasPrefix("#") && (u.themeColor.count == 7 || u.themeColor.count == 4) {
                        store.setAccentHex(u.themeColor)
                        accentHex = u.themeColor
                    }
                    user = u
                    likes = me.likes
                    playlists = me.playlists
                    loadFriends()
                } else {
                    store.setAuthToken("")
                    store.setUser(nil)
                    user = nil
                    authToken = ""
                }
            }
            loadHome(force: true)
        }
    }

    func showToast(_ msg: String) {
        toastTask?.cancel()
        toastMessage = msg
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_600_000_000)
            toastMessage = nil
        }
    }

    func selectTab(_ tab: NavTab) {
        if case .chat = subRoute { stopChatPolling() }
        selectedTab = tab
        subRoute = .none
        if tab == .friends && !authToken.isEmpty { loadFriends() }
        if tab == .lyrics, let tr = audio.currentTrack, lyricsTrackKey != tr.uniqueKey() {
            loadLyricsForTrack(tr)
        }
    }

    func goBackFromSubRoute() {
        if case .chat = subRoute { stopChatPolling() }
        subRoute = .none
    }

    func loadHome(force: Bool = false) {
        Task {
            if force || forYouTracks.isEmpty { isHomeLoading = true }
            let seeds = Array(Set((recentlyPlayed + likes).compactMap {
                $0.artist.components(separatedBy: CharacterSet(charactersIn: ",&")).first?.trimmingCharacters(in: .whitespaces)
            }.filter { !$0.isEmpty })).prefix(4)
            let feed = await api.getHome(artists: Array(seeds))
            let charts = feed.charts.isEmpty ? await api.getMostPlayed() : feed.charts
            isHomeLoading = false
            forYouTracks = feed.forYou.isEmpty ? charts : feed.forYou
            chartTracks = charts
            topArtists = feed.artists
        }
    }

    func onSearchQueryChange(_ q: String) {
        searchQuery = q
        suggestTask?.cancel()
        let clean = q.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.count >= 2 {
            suggestTask = Task {
                try? await Task.sleep(nanoseconds: 220_000_000)
                if !Task.isCancelled {
                    searchSuggestions = await api.suggest(query: clean)
                }
            }
        } else {
            searchSuggestions = []
        }
    }

    func performSearch(_ raw: String? = nil) {
        let q = (raw ?? searchQuery).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return }
        store.addSearchHistory(q)
        selectedTab = .search
        subRoute = .none
        searchQuery = q
        searchSuggestions = []
        searchHistory = store.getSearchHistory()
        isSearching = true
        Task {
            async let prev = api.previewArtists(query: q)
            async let trks = api.search(query: q, mode: searchFilter)
            searchArtistPreviews = await prev
            searchResults = await trks
            isSearching = false
        }
    }

    func clearSearch() {
        searchQuery = ""
        searchResults = []
        searchArtistPreviews = []
        searchSuggestions = []
    }

    func removeSearchHistory(_ q: String) {
        store.removeSearchHistory(q)
        searchHistory = store.getSearchHistory()
    }

    func openArtist(name: String, browseId: String = "") {
        let clean = name.components(separatedBy: CharacterSet(charactersIn: ",&")).first?.trimmingCharacters(in: .whitespaces) ?? name
        showFullPlayer = false
        subRoute = .artist(name: clean.isEmpty ? name : clean, browseId: browseId)
        isArtistLoading = true
        artistProfile = nil
        Task {
            artistProfile = await api.getArtistProfile(name: clean.isEmpty ? name : clean, browseId: browseId)
            isArtistLoading = false
        }
    }

    func openAlbum(browseId: String, titleHint: String = "", coverHint: String = "") {
        subRoute = .album(browseId: browseId, titleHint: titleHint, coverHint: coverHint)
        isAlbumLoading = true
        albumData = nil
        Task {
            albumData = await api.getAlbum(browseId: browseId)
            isAlbumLoading = false
        }
    }

    func isLiked(_ track: Track?) -> Bool {
        guard let tr = track else { return false }
        let k = tr.uniqueKey()
        return likes.contains { $0.uniqueKey() == k }
    }

    func toggleLike(_ track: Track) {
        let k = track.uniqueKey()
        let exists = likes.contains { $0.uniqueKey() == k }
        likes = exists ? likes.filter { $0.uniqueKey() != k } : ([track] + likes)
        store.setLikes(likes)
        showToast(exists ? (isGerman ? "Aus Lieblingssongs entfernt" : "Removed from Liked Songs")
                         : (isGerman ? "Zu Lieblingssongs hinzugefügt" : "Added to Liked Songs"))
        Task { await api.syncLibrary(likes: likes, playlists: playlists) }
    }

    func createPlaylist(_ name: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let pl = UserPlaylist(id: "pl_\(UUID().uuidString.prefix(8))", name: clean, tracks: [])
        playlists.append(pl)
        store.setPlaylists(playlists)
        showNewPlaylistDialog = false
        showToast(isGerman ? "Playlist \"\(clean)\" erstellt" : "Created \"\(clean)\"")
        Task { await api.syncLibrary(likes: likes, playlists: playlists) }
    }

    func deletePlaylist(_ id: String) {
        playlists.removeAll { $0.id == id }
        store.setPlaylists(playlists)
        if case let .playlistDetail(pid) = subRoute, pid == id { subRoute = .none }
        Task { await api.syncLibrary(likes: likes, playlists: playlists) }
    }

    func addTrackToPlaylist(playlistId: String, track: Track) {
        let k = track.uniqueKey()
        playlists = playlists.map { pl in
            var copy = pl
            if copy.id == playlistId && !copy.tracks.contains(where: { $0.uniqueKey() == k }) {
                copy.tracks.append(track)
            }
            return copy
        }
        store.setPlaylists(playlists)
        trackForPlaylistSheet = nil
        showToast(isGerman ? "Zur Playlist hinzugefügt" : "Added to playlist")
        Task { await api.syncLibrary(likes: likes, playlists: playlists) }
    }

    func removeTrackFromPlaylist(playlistId: String, index: Int) {
        playlists = playlists.map { pl in
            var copy = pl
            if copy.id == playlistId && copy.tracks.indices.contains(index) {
                copy.tracks.remove(at: index)
            }
            return copy
        }
        store.setPlaylists(playlists)
        Task { await api.syncLibrary(likes: likes, playlists: playlists) }
    }

    func importPlaylist(_ raw: String) {
        let input = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty else { return }
        let isUrl = input.hasPrefix("http://") || input.hasPrefix("https://")
        showImportDialog = false
        showToast(isGerman ? "Importiere Tracks…" : "Importing tracks…")
        Task {
            let res = await api.importPlaylist(url: isUrl ? input : "", text: isUrl ? "" : input)
            if res.ok && !res.tracks.isEmpty {
                let pl = UserPlaylist(id: "pl_\(UUID().uuidString.prefix(8))", name: res.name.isEmpty ? "Import" : res.name, tracks: res.tracks)
                playlists.append(pl)
                store.setPlaylists(playlists)
                await api.syncLibrary(likes: likes, playlists: playlists)
                showToast(isGerman ? "\(res.tracks.count) Songs importiert!" : "Imported \(res.tracks.count) tracks!")
            } else {
                showToast(res.error.isEmpty ? (isGerman ? "Import fehlgeschlagen" : "Import failed") : res.error)
            }
        }
    }

    func toggleOfflineDownload(_ track: Track) {
        let key = track.uniqueKey()
        if store.isTrackOffline(key) {
            store.deleteOfflineFile(key)
            offlineTracks = store.getOfflineTracks()
            offlineKeys.remove(key)
            showToast(isGerman ? "Offline-Kopie gelöscht" : "Removed offline copy")
            return
        }
        guard !downloadingKeys.contains(key) else { return }
        downloadingKeys.insert(key)
        showToast(isGerman ? "Lade für Offline-Wiedergabe…" : "Downloading for offline…")
        Task {
            let streamUrl = track.streamUrl.contains("/cache/") ? track.streamUrl : await api.resolveStream(track: track)
            let dest = store.offlineFileURL(forKey: key)
            let ok: Bool
            if !streamUrl.isEmpty {
                ok = await api.downloadFile(urlStr: streamUrl, destURL: dest)
            } else {
                ok = false
            }
            downloadingKeys.remove(key)
            if ok {
                store.addOfflineTrackMeta(track)
                offlineTracks = store.getOfflineTracks()
                offlineKeys.insert(key)
                showToast(isGerman ? "Offline gespeichert ✓" : "Saved offline ✓")
            } else {
                showToast(isGerman ? "Download fehlgeschlagen" : "Download failed")
            }
        }
    }

    func loadLyricsForTrack(_ track: Track) {
        let key = track.uniqueKey()
        let saved = store.getLyricOffset(key)
        lyricsLoading = true
        lyricsTrackKey = key
        lyricsLines = []
        lyricsSynced = false
        lyricsOffsetSec = saved ?? 0
        lyricsAutoMode = false
        Task {
            let res = await api.getLyrics(track: track)
            var off = saved ?? 0
            var autoMode = res.autoTimed && saved == nil
            if res.ok && res.synced && !res.lines.isEmpty && track.duration > 0 && saved == nil && !res.autoTimed {
                let firstSec = res.lines.first(where: { $0.sec != nil })?.sec ?? 0
                let auto = await api.getLyricsAutoSync(trackUrl: track.targetUrl, trackDur: Double(track.duration), lyricDur: res.duration, firstLyric: firstSec)
                if auto.offset != 0 {
                    off = auto.offset
                    autoMode = true
                }
            }
            if lyricsTrackKey == key {
                lyricsLoading = false
                lyricsLines = res.lines
                lyricsSynced = res.synced
                lyricsOffsetSec = off
                lyricsAutoMode = autoMode
            }
        }
    }

    func shiftLyricsOffset(_ delta: Double) {
        let next = ((lyricsOffsetSec + delta) * 10).rounded() / 10
        lyricsOffsetSec = next
        lyricsAutoMode = false
        if !lyricsTrackKey.isEmpty { store.setLyricOffset(lyricsTrackKey, offsetSec: next) }
    }

    func resetLyricsOffset() {
        lyricsOffsetSec = 0
        lyricsAutoMode = false
        if !lyricsTrackKey.isEmpty { store.setLyricOffset(lyricsTrackKey, offsetSec: 0) }
    }

    func toggleFullPlayerLyrics() {
        fullPlayerLyricsMode.toggle()
        if let tr = audio.currentTrack, lyricsTrackKey != tr.uniqueKey() {
            loadLyricsForTrack(tr)
        }
    }

    func login(userOrEmail: String, password: String, onError: @escaping (String) -> Void) {
        Task {
            let res = await api.login(username: userOrEmail.trimmingCharacters(in: .whitespaces), password: password)
            if res.ok, !res.token.isEmpty, let u = res.user {
                applyAuth(res, user: u)
            } else {
                onError(res.error.isEmpty ? "Login failed" : res.error)
            }
        }
    }

    func register(username: String, email: String, password: String, onError: @escaping (String) -> Void) {
        Task {
            let res = await api.register(username: username.trimmingCharacters(in: .whitespaces), email: email.trimmingCharacters(in: .whitespaces), password: password)
            if res.ok, !res.token.isEmpty, let u = res.user {
                applyAuth(res, user: u)
            } else {
                onError(res.error.isEmpty ? "Registration failed" : res.error)
            }
        }
    }

    private func applyAuth(_ res: AuthResponse, user u: UserProfile) {
        store.setAuthToken(res.token)
        store.setUser(u)
        let mergedLikes = res.likes.isEmpty ? likes : res.likes
        let mergedPlaylists = res.playlists.isEmpty ? playlists : res.playlists
        store.setLikes(mergedLikes)
        store.setPlaylists(mergedPlaylists)
        if u.themeColor.hasPrefix("#") && (u.themeColor.count == 7 || u.themeColor.count == 4) {
            store.setAccentHex(u.themeColor)
            accentHex = u.themeColor
        }
        authToken = res.token
        user = u
        likes = mergedLikes
        playlists = mergedPlaylists
        showAuthSheet = false
        showToast(isGerman ? "Willkommen, \(u.username)!" : "Welcome, \(u.username)!")
        Task { await api.syncLibrary(likes: mergedLikes, playlists: mergedPlaylists) }
        loadFriends()
    }

    func logout() {
        leaveJam()
        stopChatPolling()
        store.setAuthToken("")
        store.setUser(nil)
        authToken = ""
        user = nil
        friends = []
        incomingRequests = []
        showProfileSheet = false
        showToast(isGerman ? "Abgemeldet" : "Signed out")
    }

    func saveProfile(avatar: String, banner: String, bio: String, themeHex: String) {
        store.setAccentHex(themeHex)
        accentHex = themeHex
        Task {
            if !authToken.isEmpty {
                let res = await api.updateProfile(avatar: avatar, banner: banner, bio: bio, themeColor: themeHex)
                if res.ok, let u = res.user {
                    store.setUser(u)
                    user = u
                }
            }
            showProfileSheet = false
            showToast(isGerman ? "Profil gespeichert" : "Profile saved")
        }
    }

    func toggleLanguage() {
        let next = isGerman ? "en" : "de"
        store.setLanguage(next)
        isGerman = (next == "de")
        loadHome(force: true)
    }

    func loadFriends() {
        guard !authToken.isEmpty else { return }
        Task {
            isFriendsLoading = true
            let res = await api.getFriends()
            isFriendsLoading = false
            friends = res.friends
            incomingRequests = res.incoming
        }
    }

    func sendFriendRequest(_ username: String) {
        let clean = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        Task {
            let res = await api.sendFriendRequest(username: clean)
            if res.ok { showToast(isGerman ? "Anfrage gesendet" : "Request sent"); loadFriends() }
            else { showToast(res.error.isEmpty ? "Error" : res.error) }
        }
    }

    func respondFriend(id: Int, accept: Bool) {
        Task {
            _ = await api.respondFriend(friendId: id, action: accept ? "accept" : "reject")
            loadFriends()
        }
    }

    func removeFriend(id: Int) {
        Task {
            _ = await api.removeFriend(friendId: id)
            selectedFriendModal = nil
            loadFriends()
        }
    }

    func openChat(_ friend: FriendItem) {
        selectedTab = .friends
        subRoute = .chat(friend: friend)
        chatMessages = []
        selectedFriendModal = nil
        startChatPolling(friendId: friend.id)
    }

    private func startChatPolling(friendId: Int) {
        chatPollTask?.cancel()
        chatPollTask = Task {
            var lastId = 0
            while !Task.isCancelled {
                let res = await api.getChat(friendId: friendId, afterId: lastId)
                if res.ok && !res.messages.isEmpty {
                    let existingIds = Set(chatMessages.map { $0.id })
                    let fresh = res.messages.filter { !existingIds.contains($0.id) }
                    if !fresh.isEmpty {
                        chatMessages.append(contentsOf: fresh)
                        lastId = chatMessages.map { $0.id }.max() ?? lastId
                    }
                }
                try? await Task.sleep(nanoseconds: 2_800_000_000)
            }
        }
    }

    func stopChatPolling() {
        chatPollTask?.cancel()
        chatPollTask = nil
    }

    func sendChatText(friendId: Int, text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        Task {
            _ = await api.sendChatMessage(receiverId: friendId, text: clean)
            let lastId = chatMessages.map { $0.id }.max() ?? 0
            let res = await api.getChat(friendId: friendId, afterId: lastId)
            if res.ok && !res.messages.isEmpty {
                let existingIds = Set(chatMessages.map { $0.id })
                chatMessages.append(contentsOf: res.messages.filter { !existingIds.contains($0.id) })
            }
        }
    }

    func sendTrackToFriend(friendId: Int, track: Track) {
        Task {
            _ = await api.sendChatMessage(receiverId: friendId, track: track)
            trackForShareSheet = nil
            showToast(isGerman ? "Song im Chat gesendet" : "Sent song in chat")
        }
    }

    func startJam() {
        guard !authToken.isEmpty else { showAuthSheet = true; return }
        Task {
            let res = await api.createJam(track: audio.currentTrack, queue: audio.queue, positionMs: audio.positionMs, isPlaying: audio.isPlaying)
            if res.ok {
                activeJam = res
                startJamPolling(code: res.code)
                showToast("Jam \(res.code) aktiv!")
            } else {
                showToast(res.error.isEmpty ? "Jam error" : res.error)
            }
        }
    }

    func joinJam(_ code: String) {
        let clean = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !clean.isEmpty else { return }
        guard !authToken.isEmpty else { showAuthSheet = true; return }
        Task {
            let res = await api.joinJam(code: clean)
            if res.ok {
                activeJam = res
                startJamPolling(code: res.code)
                if user?.id != res.hostId {
                    audio.applyJamRemoteState(track: res.track, jamQueue: res.queue, playing: res.isPlaying, posMs: res.positionMs)
                }
                showToast("Jam \(res.code) beigetreten")
            } else {
                showToast(res.error.isEmpty ? "Jam not found" : res.error)
            }
        }
    }

    func inviteFriendToJam(friendId: Int) {
        guard let code = activeJam?.code else { return }
        Task {
            _ = await api.sendChatMessage(receiverId: friendId, jamCode: code)
            showToast(isGerman ? "Jam-Einladung gesendet" : "Jam invite sent")
        }
    }

    func leaveJam() {
        guard let code = activeJam?.code else { return }
        jamPollTask?.cancel()
        jamPollTask = nil
        activeJam = nil
        Task.detached { [api = self.api] in await api.leaveJam(code: code) }
    }

    private func startJamPolling(code: String) {
        jamPollTask?.cancel()
        jamPollTask = Task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                let st = await api.getJamState(code: code)
                if !st.ok {
                    activeJam = nil
                    break
                }
                activeJam = st
                if let me = user, st.hostId != me.id {
                    audio.applyJamRemoteState(track: st.track, jamQueue: st.queue, playing: st.isPlaying, posMs: st.positionMs)
                }
            }
        }
    }

    func handleDeepLink(_ url: URL) {
        let scheme = url.scheme?.lowercased() ?? ""
        let host = url.host?.lowercased() ?? ""
        let path = url.path
        if (scheme == "https" || scheme == "http") && host == "hausdurchsuchung.online" && path.hasPrefix("/s/") {
            let sid = path.replacingOccurrences(of: "/s/", with: "").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            if !sid.isEmpty {
                Task {
                    let res = await api.resolveShareId(sid)
                    if res.ok, let tr = res.track {
                        audio.playFromExternalTrack(tr)
                        showFullPlayer = true
                    }
                }
            }
        } else if scheme == "aura" || scheme == "liner" {
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let q = comps?.queryItems?.first(where: { $0.name == "q" || $0.name == "query" })?.value ?? ""
            let sid = comps?.queryItems?.first(where: { $0.name == "id" || $0.name == "share" })?.value ?? ""
            if !sid.isEmpty {
                Task {
                    let res = await api.resolveShareId(sid)
                    if res.ok, let tr = res.track {
                        audio.playFromExternalTrack(tr)
                        showFullPlayer = true
                    }
                }
            } else if !q.isEmpty {
                performSearch(q)
            }
        }
    }
}
