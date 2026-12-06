import SwiftUI
import UIKit

private func fmtMs(_ ms: Int64) -> String {
    guard ms > 0 else { return "0:00" }
    let s = ms / 1000
    return String(format: "%d:%02d", s / 60, s % 60)
}

struct FullPlayerOverlay: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer
    @State private var isScrubbing = false
    @State private var scrubMs: Double = 0

    var body: some View {
        if let track = audio.currentTrack {
            let isLiked = vm.isLiked(track)
            let isOffline = vm.offlineKeys.contains(track.uniqueKey())
            let lyricsActive = vm.fullPlayerLyricsMode
            let dur = max(1.0, Double(audio.durationMs))
            let shownPos = isScrubbing ? scrubMs : min(dur, max(0, Double(audio.positionMs)))

            ZStack {
                Color(red: 10/255, green: 10/255, blue: 15/255).ignoresSafeArea()
                if !track.cover.isEmpty {
                    CachedCoverImage(urlString: track.cover, cornerRadius: 0)
                        .blur(radius: 55)
                        .opacity(0.36)
                        .ignoresSafeArea()
                }
                LinearGradient(
                    colors: [vm.accentColor.opacity(0.22), Color(red: 10/255, green: 10/255, blue: 15/255).opacity(0.84), AuraPalette.bg],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                VStack(spacing: 12) {
                    // Top bar
                    HStack {
                        Button { vm.showFullPlayer = false } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.white.opacity(0.12))
                                .clipShape(Circle())
                        }
                        Spacer()
                        Text(track.source.isEmpty ? "AURA PLAYER" : track.source.uppercased())
                            .font(.system(size: 11, weight: .bold))
                            .tracking(1.2)
                            .foregroundColor(.white.opacity(0.72))
                        Spacer()
                        HStack(spacing: 8) {
                            Button { vm.showCarMode = true } label: {
                                Image(systemName: "car.fill")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.white.opacity(0.12))
                                    .clipShape(Circle())
                            }
                            Button { vm.trackForShareSheet = track } label: {
                                Image(systemName: "square.and.arrow.up")
                                    .font(.system(size: 15))
                                    .foregroundColor(.white)
                                    .frame(width: 36, height: 36)
                                    .background(Color.white.opacity(0.12))
                                    .clipShape(Circle())
                            }
                        }
                    }

                    // Center stage
                    if !lyricsActive {
                        Spacer()
                        CachedCoverImage(urlString: track.cover, size: min(UIScreen.main.bounds.width * 0.80, 330), cornerRadius: 18)
                            .shadow(color: .black.opacity(0.75), radius: 28, y: 14)
                            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
                        Spacer()
                    } else {
                        VStack(spacing: 8) {
                            HStack(spacing: 12) {
                                CachedCoverImage(urlString: track.cover, size: 52, cornerRadius: 10)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(track.title).font(.system(size: 15, weight: .bold)).foregroundColor(.white).lineLimit(1)
                                    Text(track.artist).font(.system(size: 12.5)).foregroundColor(.white.opacity(0.7)).lineLimit(1)
                                }
                                Spacer()
                            }
                            LyricsSyncBar(
                                offsetSec: vm.lyricsOffsetSec,
                                autoMode: vm.lyricsAutoMode,
                                accent: vm.accentColor,
                                onShift: { vm.shiftLyricsOffset($0) },
                                onReset: { vm.resetLyricsOffset() }
                            )
                            SyncedLyricsViewport(
                                track: track,
                                lines: vm.lyricsLines,
                                synced: vm.lyricsSynced,
                                loading: vm.lyricsLoading,
                                positionMs: audio.positionMs,
                                offsetSec: vm.lyricsOffsetSec,
                                isGerman: vm.isGerman,
                                accent: vm.accentColor,
                                compact: true,
                                onSeekMs: { audio.seekTo(ms: $0) }
                            )
                        }
                        .frame(maxHeight: .infinity)
                    }

                    // Meta row
                    if !lyricsActive {
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(track.title)
                                    .font(.system(size: 21, weight: .black))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.system(size: 14.5))
                                    .foregroundColor(AuraPalette.textSub)
                                    .lineLimit(1)
                                    .onTapGesture {
                                        if !track.artist.isEmpty { vm.openArtist(name: track.artist) }
                                    }
                            }
                            Spacer()
                            Button { vm.toggleLike(track) } label: {
                                Image(systemName: isLiked ? "heart.fill" : "heart")
                                    .font(.system(size: 17))
                                    .foregroundColor(isLiked ? vm.accentColor : .white)
                                    .frame(width: 38, height: 38)
                                    .background(Color.white.opacity(0.1))
                                    .clipShape(Circle())
                            }
                            Button { vm.trackForPlaylistSheet = track } label: {
                                Image(systemName: "plus")
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundColor(.white)
                                    .frame(width: 38, height: 38)
                                    .background(Color.white.opacity(0.1))
                                    .clipShape(Circle())
                            }
                        }
                    }

                    // Seek slider
                    VStack(spacing: 4) {
                        Slider(
                            value: Binding(
                                get: { shownPos },
                                set: { isScrubbing = true; scrubMs = $0 }
                            ),
                            in: 0...dur,
                            onEditingChanged: { editing in
                                if !editing {
                                    audio.seekTo(ms: Int64(scrubMs))
                                    isScrubbing = false
                                }
                            }
                        )
                        .tint(.white)

                        HStack {
                            Text(fmtMs(Int64(shownPos))).font(.system(size: 11, weight: .semibold)).foregroundColor(AuraPalette.textSub)
                            Spacer()
                            Text(fmtMs(audio.durationMs)).font(.system(size: 11, weight: .semibold)).foregroundColor(AuraPalette.textSub)
                        }
                    }

                    // Main controls
                    HStack {
                        Button { audio.toggleShuffle() } label: {
                            Image(systemName: "shuffle")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(audio.shuffle ? vm.accentColor : AuraPalette.textSub)
                        }
                        Spacer()
                        Button { audio.seekRelative(deltaMs: -10_000) } label: {
                            Text("-10s").font(.system(size: 12, weight: .bold)).foregroundColor(AuraPalette.textSub)
                        }
                        Spacer()
                        Button { audio.previous() } label: {
                            Image(systemName: "backward.end.fill").font(.system(size: 26)).foregroundColor(.white)
                        }
                        Spacer()
                        Button { audio.togglePlayPause() } label: {
                            ZStack {
                                Circle().fill(Color.white).frame(width: 64, height: 64)
                                    .shadow(color: .black.opacity(0.45), radius: 12)
                                if audio.isBuffering {
                                    ProgressView().tint(.black)
                                } else {
                                    Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                                        .font(.system(size: 26, weight: .bold))
                                        .foregroundColor(Color(red: 9/255, green: 9/255, blue: 11/255))
                                }
                            }
                        }
                        Spacer()
                        Button { audio.next() } label: {
                            Image(systemName: "forward.end.fill").font(.system(size: 26)).foregroundColor(.white)
                        }
                        Spacer()
                        Button { audio.seekRelative(deltaMs: 10_000) } label: {
                            Text("+10s").font(.system(size: 12, weight: .bold)).foregroundColor(AuraPalette.textSub)
                        }
                        Spacer()
                        Button { audio.cycleRepeatMode() } label: {
                            Image(systemName: audio.repeatMode == .one ? "repeat.1" : "repeat")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(audio.repeatMode != .off ? vm.accentColor : AuraPalette.textSub)
                        }
                    }
                    .padding(.vertical, 4)

                    // Bottom chips
                    HStack(spacing: 8) {
                        fpChip("Lyrics", active: lyricsActive) { vm.toggleFullPlayerLyrics() }
                        fpChip("Studio", active: false) { vm.showStudioSheet = true }
                        fpChip("Queue", active: false) { vm.showQueueSheet = true }
                        fpChip(isOffline ? "Offline ✓" : "Offline", active: isOffline) { vm.toggleOfflineDownload(track) }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
            .gesture(
                DragGesture(minimumDistance: 45).onEnded { val in
                    if val.translation.height > 90 { vm.showFullPlayer = false }
                }
            )
        }
    }

    private func fpChip(_ lbl: String, active: Bool, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(lbl)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(active ? .black : .white)
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .background(active ? Color.white : Color.white.opacity(0.1))
                .clipShape(Capsule())
        }
    }
}

struct CarModeOverlay: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack {
                HStack {
                    Text(vm.strings.carMode.uppercased())
                        .font(.system(size: 13, weight: .black))
                        .tracking(1.5)
                        .foregroundColor(vm.accentColor)
                    Spacer()
                    Button { vm.showCarMode = false } label: {
                        Image(systemName: "xmark").font(.system(size: 22, weight: .bold)).foregroundColor(.white)
                    }
                }
                Spacer()
                Text(audio.currentTrack?.title ?? "Aura")
                    .font(.system(size: 28, weight: .black))
                    .foregroundColor(.white)
                    .multilineTextAlignment(.center)
                Text(audio.currentTrack?.artist ?? "")
                    .font(.system(size: 18))
                    .foregroundColor(AuraPalette.textSub)
                    .padding(.top, 4)
                Spacer()
                HStack(spacing: 30) {
                    Button { audio.previous() } label: {
                        Image(systemName: "backward.end.fill").font(.system(size: 36)).foregroundColor(.white)
                            .frame(width: 82, height: 82).background(AuraPalette.surface2).clipShape(Circle())
                    }
                    Button { audio.togglePlayPause() } label: {
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill").font(.system(size: 44)).foregroundColor(.black)
                            .frame(width: 106, height: 106).background(Color.white).clipShape(Circle())
                    }
                    Button { audio.next() } label: {
                        Image(systemName: "forward.end.fill").font(.system(size: 36)).foregroundColor(.white)
                            .frame(width: 82, height: 82).background(AuraPalette.surface2).clipShape(Circle())
                    }
                }
                Spacer()
            }
            .padding(24)
        }
    }
}

struct StudioTimerSheet: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(vm.strings.speed.uppercased())
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(AuraPalette.textDim)
                    HStack(spacing: 8) {
                        ForEach([Float(0.75), 0.9, 1.0, 1.15, 1.25, 1.5], id: \.self) { sp in
                            let sel = abs(audio.playbackSpeed - sp) < 0.02
                            Button { audio.setSpeed(sp) } label: {
                                Text("\(String(format: "%.2g", sp))x")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(sel ? .black : .white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(sel ? vm.accentColor : AuraPalette.surface2)
                                    .clipShape(Capsule())
                            }
                        }
                    }

                    HStack {
                        Text(vm.strings.sleepTimer.uppercased())
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(AuraPalette.textDim)
                        Spacer()
                        Text(audio.sleepRemainingSec > 0 ? String(format: "%d:%02d", audio.sleepRemainingSec / 60, audio.sleepRemainingSec % 60) : vm.strings.off)
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundColor(vm.accentColor)
                    }
                    HStack(spacing: 8) {
                        ForEach([0, 15, 30, 45, 60], id: \.self) { m in
                            let sel = (m == 0 && audio.sleepRemainingSec == 0)
                            Button { audio.setSleepTimer(minutes: m) } label: {
                                Text(m == 0 ? vm.strings.off : "\(m)m")
                                    .font(.system(size: 12.5, weight: .bold))
                                    .foregroundColor(sel ? .black : .white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(sel ? vm.accentColor : AuraPalette.surface2)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                .padding(20)
            }
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle("Aura Studio")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { vm.showStudioSheet = false }.foregroundColor(vm.accentColor)
                }
            }
        }
    }
}

struct QueueSheet: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(audio.queue.enumerated()), id: \.offset) { idx, tr in
                    let isCur = idx == audio.queueIndex
                    HStack {
                        Text("\(idx + 1)").font(.system(size: 13, weight: .bold)).foregroundColor(isCur ? vm.accentColor : AuraPalette.textDim).frame(width: 28, alignment: .leading)
                        VStack(alignment: .leading) {
                            Text(tr.title).font(.system(size: 14.5, weight: .semibold)).foregroundColor(isCur ? vm.accentColor : .white).lineLimit(1)
                            Text(tr.artist).font(.system(size: 12)).foregroundColor(AuraPalette.textSub).lineLimit(1)
                        }
                    }
                    .listRowBackground(isCur ? vm.accentColor.opacity(0.14) : AuraPalette.surface)
                    .contentShape(Rectangle())
                    .onTapGesture { audio.playTrack(index: idx, newQueue: audio.queue) }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(vm.strings.queue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { vm.showQueueSheet = false }.foregroundColor(vm.accentColor)
                }
            }
        }
    }
}

struct AuthSheet: View {
    @ObservedObject var vm: AuraViewModel
    @State private var mode = "login"
    @State private var username = ""
    @State private var email = ""
    @State private var password = ""
    @State private var resetCode = ""
    @State private var errorMsg = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                HStack(spacing: 8) {
                    modePill("login", vm.strings.login)
                    modePill("register", vm.strings.register)
                }
                TextField(mode == "register" ? "Username" : "Username / E-Mail", text: $username)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                if mode == "register" {
                    TextField("E-Mail", text: $email)
                        .autocorrectionDisabled().textInputAutocapitalization(.never)
                        .padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                if mode == "forgot" {
                    TextField("Reset Code", text: $resetCode)
                        .padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                }
                SecureField(mode == "forgot" ? "Neues Passwort" : "Passwort", text: $password)
                    .padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                if !errorMsg.isEmpty {
                    Text(errorMsg).font(.system(size: 13)).foregroundColor(AuraPalette.rose)
                }
                Button {
                    errorMsg = ""
                    if mode == "login" {
                        vm.login(userOrEmail: username, password: password) { errorMsg = $0 }
                    } else if mode == "register" {
                        vm.register(username: username, email: email, password: password) { errorMsg = $0 }
                    } else {
                        Task {
                            if resetCode.isEmpty {
                                let r = await vm.api.forgotPassword(identifier: username)
                                errorMsg = r.error.isEmpty ? (vm.isGerman ? "Code gesendet" : "Code sent") : r.error
                            } else {
                                let r = await vm.api.resetPassword(identifier: username, code: resetCode, newPassword: password)
                                if r.ok { mode = "login"; errorMsg = "" } else { errorMsg = r.error }
                            }
                        }
                    }
                } label: {
                    Text(mode == "register" ? vm.strings.register : (mode == "forgot" ? "Reset" : vm.strings.login))
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(vm.accentColor)
                        .clipShape(Capsule())
                }
                if mode == "login" {
                    Button(vm.strings.forgotPw) { mode = "forgot"; errorMsg = "" }
                        .foregroundColor(AuraPalette.textSub)
                }
                Spacer()
            }
            .padding(20)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(mode == "register" ? vm.strings.registerTitle : vm.strings.loginTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { vm.showAuthSheet = false }.foregroundColor(AuraPalette.textSub)
                }
            }
        }
    }

    private func modePill(_ m: String, _ title: String) -> some View {
        Button { mode = m; errorMsg = "" } label: {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(mode == m ? .black : .white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(mode == m ? vm.accentColor : AuraPalette.surface2)
                .clipShape(Capsule())
        }
    }
}

struct ProfileSettingsSheet: View {
    @ObservedObject var vm: AuraViewModel
    @State private var avatar = ""
    @State private var banner = ""
    @State private var bio = ""
    @State private var pickedHex = "#1DB954"

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let u = vm.user {
                        Text("\(u.username) (\(u.email.isEmpty ? "Aura Account" : u.email))")
                            .font(.system(size: 13, weight: .bold)).foregroundColor(vm.accentColor)
                        TextField("Avatar URL", text: $avatar).padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                        TextField("Banner URL", text: $banner).padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                        TextField("Bio", text: $bio).padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                    } else {
                        Button(vm.strings.login) { vm.showProfileSheet = false; vm.showAuthSheet = true }
                            .foregroundColor(vm.accentColor)
                    }

                    Text(vm.strings.themeColor).font(.system(size: 12, weight: .bold)).foregroundColor(AuraPalette.textSub)
                    HStack(spacing: 10) {
                        ForEach(AuraPalette.swatches, id: \.self) { hex in
                            let sel = pickedHex.caseInsensitiveCompare(hex) == .orderedSame
                            Circle()
                                .fill(AuraPalette.color(fromHex: hex))
                                .frame(width: 34, height: 34)
                                .overlay(Circle().stroke(sel ? Color.white : AuraPalette.border, lineWidth: sel ? 2.5 : 1))
                                .overlay(sel ? Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)).foregroundColor(.black) : nil)
                                .onTapGesture { pickedHex = hex }
                        }
                    }

                    HStack {
                        Text("\(vm.strings.language): \(vm.isGerman ? "Deutsch" : "English")").foregroundColor(.white)
                        Spacer()
                        Button(vm.isGerman ? "Switch to EN" : "Auf DE wechseln") { vm.toggleLanguage() }
                            .font(.system(size: 12, weight: .bold)).foregroundColor(vm.accentColor)
                    }

                    Button {
                        vm.saveProfile(avatar: avatar, banner: banner, bio: bio, themeHex: pickedHex)
                    } label: {
                        Text(vm.isGerman ? "Speichern" : "Save")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.black)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(vm.accentColor)
                            .clipShape(Capsule())
                    }

                    if vm.user != nil {
                        Button(vm.strings.logout, role: .destructive) { vm.logout() }
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(20)
            }
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(vm.strings.profile)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                avatar = vm.user?.avatar ?? ""
                banner = vm.user?.banner ?? ""
                bio = vm.user?.bio ?? ""
                pickedHex = vm.accentHex
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { vm.showProfileSheet = false }.foregroundColor(AuraPalette.textSub)
                }
            }
        }
    }
}

struct PlaylistPickerSheet: View {
    let track: Track
    @ObservedObject var vm: AuraViewModel

    var body: some View {
        NavigationStack {
            List {
                if vm.playlists.isEmpty {
                    Button(vm.strings.createPlaylist) {
                        vm.trackForPlaylistSheet = nil
                        vm.showNewPlaylistDialog = true
                    }
                    .foregroundColor(vm.accentColor)
                } else {
                    ForEach(vm.playlists) { pl in
                        HStack {
                            Text(pl.name).font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                            Spacer()
                            Text("\(pl.tracks.count)").foregroundColor(AuraPalette.textSub)
                        }
                        .listRowBackground(AuraPalette.surface2)
                        .contentShape(Rectangle())
                        .onTapGesture { vm.addTrackToPlaylist(playlistId: pl.id, track: track) }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(vm.strings.addToPlaylist)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { vm.trackForPlaylistSheet = nil }.foregroundColor(AuraPalette.textSub)
                }
            }
        }
    }
}

struct ShareSheet: View {
    let track: Track
    @ObservedObject var vm: AuraViewModel
    @State private var shareUrlItem: SharePayload?

    struct SharePayload: Identifiable {
        let id = UUID()
        let text: String
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("\(track.title) – \(track.artist)")
                    .font(.system(size: 14, weight: .semibold)).foregroundColor(AuraPalette.textSub)

                Button {
                    Task {
                        let res = await vm.api.createShareLink(track: track)
                        let url = res.url.isEmpty ? "https://hausdurchsuchung.online/s/\(res.id)" : res.url
                        shareUrlItem = SharePayload(text: "🎵 \(track.title) – \(track.artist) auf Aura anhören:\n\(url)")
                    }
                } label: {
                    HStack { Image(systemName: "square.and.arrow.up"); Text(vm.isGerman ? "Link extern teilen" : "Share link") }
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(vm.accentColor)
                        .clipShape(Capsule())
                }

                if !vm.friends.isEmpty {
                    Text(vm.isGerman ? "An Freund senden:" : "Send to friend:").font(.system(size: 12, weight: .bold)).foregroundColor(AuraPalette.textDim)
                    ScrollView {
                        VStack(spacing: 8) {
                            ForEach(vm.friends) { fr in
                                HStack {
                                    Text(fr.username).font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                                    Spacer()
                                    Text(vm.isGerman ? "Senden" : "Send").font(.system(size: 13, weight: .bold)).foregroundColor(vm.accentColor)
                                }
                                .padding(12)
                                .background(AuraPalette.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                                .onTapGesture { vm.sendTrackToFriend(friendId: fr.id, track: track) }
                            }
                        }
                    }
                }
                Spacer()
            }
            .padding(20)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(vm.strings.share)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { vm.trackForShareSheet = nil }.foregroundColor(AuraPalette.textSub)
                }
            }
            .sheet(item: $shareUrlItem) { payload in
                ShareActivityView(activityItems: [payload.text])
            }
        }
    }
}

struct ShareActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

struct CreatePlaylistSheet: View {
    @ObservedObject var vm: AuraViewModel
    @State private var name = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextField("Playlist Name", text: $name)
                    .padding(12).background(AuraPalette.surface2).clipShape(RoundedRectangle(cornerRadius: 10))
                Button { vm.createPlaylist(name) } label: {
                    Text("OK").font(.system(size: 15, weight: .bold)).foregroundColor(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 12).background(vm.accentColor).clipShape(Capsule())
                }
                Spacer()
            }
            .padding(20)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(vm.strings.createPlaylist)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { vm.showNewPlaylistDialog = false }.foregroundColor(AuraPalette.textSub)
                }
            }
        }
    }
}

struct ImportPlaylistSheet: View {
    @ObservedObject var vm: AuraViewModel
    @State private var input = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                TextEditor(text: $input)
                    .scrollContentBackground(.hidden)
                    .frame(height: 130)
                    .padding(10)
                    .background(AuraPalette.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                Button { vm.importPlaylist(input) } label: {
                    Text(vm.strings.importPlaylist).font(.system(size: 15, weight: .bold)).foregroundColor(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 12).background(vm.accentColor).clipShape(Capsule())
                }
                Spacer()
            }
            .padding(20)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(vm.strings.importPlaylist)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { vm.showImportDialog = false }.foregroundColor(AuraPalette.textSub)
                }
            }
        }
    }
}

struct FriendProfileSheet: View {
    let friend: FriendItem
    @ObservedObject var vm: AuraViewModel

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                if !friend.bio.isEmpty {
                    Text(friend.bio).font(.system(size: 14)).foregroundColor(AuraPalette.textSub)
                }
                if let np = friend.nowPlaying {
                    Text("🎵 \(np.title) – \(np.artist)").font(.system(size: 14, weight: .semibold)).foregroundColor(vm.accentColor)
                }
                Button { vm.openChat(friend) } label: {
                    Text("Chat").font(.system(size: 15, weight: .bold)).foregroundColor(.black)
                        .frame(maxWidth: .infinity).padding(.vertical, 12).background(vm.accentColor).clipShape(Capsule())
                }
                Button(vm.isGerman ? "Freund entfernen" : "Remove Friend", role: .destructive) {
                    vm.removeFriend(id: friend.id)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            }
            .padding(20)
            .background(AuraPalette.surface.ignoresSafeArea())
            .navigationTitle(friend.username)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { vm.selectedFriendModal = nil }.foregroundColor(AuraPalette.textSub)
                }
            }
        }
    }
}
