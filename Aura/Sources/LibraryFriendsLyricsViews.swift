import SwiftUI

struct LibraryView: View {
    @ObservedObject var vm: AuraViewModel

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(vm.strings.library)
                        .font(.system(size: 22, weight: .black))
                        .foregroundColor(.white)
                    Spacer()
                    Button { vm.showImportDialog = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.down.doc")
                            Text(vm.strings.importPlaylist)
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(AuraPalette.surface2)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(AuraPalette.border, lineWidth: 1))
                    }
                    Button { vm.showNewPlaylistDialog = true } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "plus")
                            Text(vm.strings.createPlaylist)
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(vm.accentColor)
                        .clipShape(Capsule())
                    }
                }

                shortcutCard(
                    title: vm.strings.likedSongs,
                    subtitle: "\(vm.likes.count) Songs",
                    colors: [AuraPalette.rose, Color(red: 159/255, green: 18/255, blue: 57/255)],
                    icon: "heart.fill"
                ) { vm.subRoute = .likesDetail }

                shortcutCard(
                    title: vm.strings.offlineSongs,
                    subtitle: "\(vm.offlineTracks.count) Songs",
                    colors: [vm.accentColor, Color(red: 21/255, green: 128/255, blue: 61/255)],
                    icon: "arrow.down.circle.fill"
                ) { vm.subRoute = .offlineDetail }

                Text(vm.strings.playlists)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(AuraPalette.textSub)
                    .padding(.top, 6)

                if vm.playlists.isEmpty {
                    Text(vm.isGerman ? "Noch keine Playlists. Erstelle eine oder importiere Spotify/YouTube/SoundCloud."
                                     : "No playlists yet. Create one or import from Spotify/YouTube/SoundCloud.")
                        .font(.system(size: 13))
                        .foregroundColor(AuraPalette.textSub)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(22)
                        .background(AuraPalette.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AuraPalette.border, lineWidth: 1))
                } else {
                    ForEach(vm.playlists) { pl in
                        HStack(spacing: 12) {
                            let cov = pl.tracks.first(where: { !$0.cover.isEmpty })?.cover ?? ""
                            CachedCoverImage(urlString: cov, size: 50, cornerRadius: 10, placeholderIcon: "music.note.list")
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pl.name).font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                                Text("\(pl.tracks.count) Songs").font(.system(size: 12)).foregroundColor(AuraPalette.textSub)
                            }
                            Spacer()
                            Button { vm.deletePlaylist(pl.id) } label: {
                                Image(systemName: "trash").font(.system(size: 15)).foregroundColor(AuraPalette.textDim)
                            }
                        }
                        .padding(12)
                        .background(AuraPalette.surface2)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AuraPalette.border, lineWidth: 1))
                        .onTapGesture { vm.subRoute = .playlistDetail(playlistId: pl.id) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 120)
        }
    }

    private func shortcutCard(title: String, subtitle: String, colors: [Color], icon: String, onTap: @escaping () -> Void) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                Text(subtitle).font(.system(size: 12.5)).foregroundColor(AuraPalette.textSub)
            }
            Spacer()
        }
        .padding(12)
        .background(AuraPalette.surface2)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(AuraPalette.border, lineWidth: 1))
        .onTapGesture(perform: onTap)
    }
}

struct LibraryDetailView: View {
    let title: String
    let tracks: [Track]
    var playlistId: String? = nil
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 12) {
                    Button { vm.goBackFromSubRoute() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Circle())
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 21, weight: .black)).foregroundColor(.white)
                        Text("\(tracks.count) Songs").font(.system(size: 12.5)).foregroundColor(AuraPalette.textSub)
                    }
                    Spacer()
                    if !tracks.isEmpty {
                        Button { audio.playTrack(index: 0, newQueue: tracks) } label: {
                            HStack(spacing: 5) { Image(systemName: "play.fill"); Text("Play") }
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(vm.accentColor)
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(16)
                .background(LinearGradient(colors: [vm.accentColor.opacity(0.22), AuraPalette.bg], startPoint: .top, endPoint: .bottom))

                if tracks.isEmpty {
                    Text(vm.isGerman ? "Noch keine Songs vorhanden." : "No tracks here yet.")
                        .foregroundColor(AuraPalette.textSub)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                } else {
                    ForEach(Array(tracks.enumerated()), id: \.element.id) { idx, tr in
                        TrackRow(
                            track: tr,
                            vm: vm,
                            audio: audio,
                            indexBadge: idx + 1,
                            removablePlaylistId: playlistId,
                            trackIndexInPlaylist: idx
                        ) {
                            audio.playTrack(index: idx, newQueue: tracks)
                        }
                    }
                }
            }
            .padding(.bottom, 120)
        }
        .background(AuraPalette.bg)
    }
}

struct FriendsView: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer
    @State private var addInput = ""
    @State private var jamCodeInput = ""

    var body: some View {
        if vm.authToken.isEmpty || vm.user == nil {
            VStack(spacing: 14) {
                Spacer()
                Image(systemName: "person.circle").font(.system(size: 52)).foregroundColor(vm.accentColor)
                Text(vm.strings.loginNeeded)
                    .font(.system(size: 15))
                    .foregroundColor(AuraPalette.textSub)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Button { vm.showAuthSheet = true } label: {
                    Text(vm.strings.login)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.black)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 10)
                        .background(vm.accentColor)
                        .clipShape(Capsule())
                }
                Spacer()
            }
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text(vm.strings.friends).font(.system(size: 22, weight: .black)).foregroundColor(.white)
                        Spacer()
                        Button { vm.loadFriends() } label: {
                            Image(systemName: "arrow.clockwise").foregroundColor(AuraPalette.textSub)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: "dot.radiowaves.left.and.right").foregroundColor(vm.accentColor)
                            Text(vm.strings.jamTitle).font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                        }
                        if let jam = vm.activeJam {
                            Text("Code: \(jam.code) • Host: \(jam.hostName) • \(jam.members.count) Hörer")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(vm.accentColor)
                            if let jt = jam.track {
                                Text("🎵 \(jt.title) – \(jt.artist)").font(.system(size: 12.5)).foregroundColor(AuraPalette.textSub)
                            }
                            Button { vm.leaveJam() } label: {
                                Text(vm.strings.leaveJam)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(AuraPalette.rose)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .overlay(Capsule().stroke(AuraPalette.rose.opacity(0.6), lineWidth: 1))
                            }
                        } else {
                            HStack(spacing: 8) {
                                Button { vm.startJam() } label: {
                                    Text(vm.strings.startJam)
                                        .font(.system(size: 12.5, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .background(vm.accentColor)
                                        .clipShape(Capsule())
                                }
                                TextField("Code", text: $jamCodeInput)
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(AuraPalette.surface3)
                                    .clipShape(Capsule())
                                Button { vm.joinJam(jamCodeInput); jamCodeInput = "" } label: {
                                    Text("Join")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(vm.accentColor)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .overlay(Capsule().stroke(vm.accentColor.opacity(0.6), lineWidth: 1))
                                }
                            }
                        }
                    }
                    .padding(14)
                    .background(AuraPalette.surface2)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(vm.accentColor.opacity(0.35), lineWidth: 1))

                    HStack(spacing: 8) {
                        TextField(vm.strings.addFriend, text: $addInput)
                            .foregroundColor(.white)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .background(AuraPalette.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        Button { vm.sendFriendRequest(addInput); addInput = "" } label: {
                            Image(systemName: "person.badge.plus")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.black)
                                .padding(12)
                                .background(vm.accentColor)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }

                    if !vm.incomingRequests.isEmpty {
                        Text(vm.isGerman ? "Anfragen" : "Requests").font(.system(size: 13, weight: .bold)).foregroundColor(AuraPalette.textSub)
                        ForEach(vm.incomingRequests) { req in
                            HStack {
                                Text(req.username).font(.system(size: 14, weight: .bold)).foregroundColor(.white)
                                Spacer()
                                Button { vm.respondFriend(id: req.id, accept: true) } label: {
                                    Image(systemName: "checkmark").foregroundColor(vm.accentColor).padding(8)
                                }
                                Button { vm.respondFriend(id: req.id, accept: false) } label: {
                                    Image(systemName: "xmark").foregroundColor(AuraPalette.rose).padding(8)
                                }
                            }
                            .padding(12)
                            .background(AuraPalette.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }

                    if vm.isFriendsLoading && vm.friends.isEmpty {
                        HStack { Spacer(); ProgressView().tint(vm.accentColor); Spacer() }.padding(.vertical, 24)
                    } else if vm.friends.isEmpty {
                        Text(vm.strings.noFriends).font(.system(size: 14)).foregroundColor(AuraPalette.textSub).padding(8)
                    } else {
                        ForEach(vm.friends) { fr in
                            HStack(spacing: 12) {
                                CachedCoverImage(urlString: fr.avatar, size: 44, cornerRadius: 22, placeholderIcon: "person.fill")
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 5) {
                                        Text(fr.username).font(.system(size: 15, weight: .bold)).foregroundColor(.white)
                                        if fr.isListening {
                                            Image(systemName: "waveform").font(.system(size: 12)).foregroundColor(vm.accentColor)
                                        }
                                    }
                                    if let np = fr.nowPlaying {
                                        Text("🎵 \(np.title) – \(np.artist)")
                                            .font(.system(size: 12))
                                            .foregroundColor(fr.isListening ? vm.accentColor : AuraPalette.textSub)
                                            .lineLimit(1)
                                            .onTapGesture {
                                                audio.playFromExternalTrack(np)
                                                vm.showFullPlayer = true
                                            }
                                    } else if !fr.bio.isEmpty {
                                        Text(fr.bio).font(.system(size: 12)).foregroundColor(AuraPalette.textDim).lineLimit(1)
                                    }
                                }
                                Spacer()
                                if vm.activeJam != nil {
                                    Button { vm.inviteFriendToJam(friendId: fr.id) } label: {
                                        Image(systemName: "dot.radiowaves.left.and.right").foregroundColor(vm.accentColor).padding(6)
                                    }
                                }
                                Button { vm.openChat(fr) } label: {
                                    Image(systemName: "bubble.left.fill").foregroundColor(AuraPalette.textSub).padding(6)
                                }
                            }
                            .padding(12)
                            .background(AuraPalette.surface2)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(AuraPalette.border, lineWidth: 1))
                            .onTapGesture { vm.selectedFriendModal = fr }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 120)
            }
        }
    }
}

struct ChatView: View {
    let friend: FriendItem
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer
    @State private var input = ""

    var body: some View {
        let myId = vm.user?.id ?? -1
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { vm.goBackFromSubRoute() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .bold)).foregroundColor(.white).padding(8)
                }
                Text(friend.username).font(.system(size: 17, weight: .bold)).foregroundColor(.white)
                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .background(AuraPalette.surface)

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(vm.chatMessages) { msg in
                            let isMe = msg.senderId == myId
                            HStack {
                                if isMe { Spacer(minLength: 48) }
                                VStack(alignment: .leading, spacing: 6) {
                                    if !msg.text.isEmpty {
                                        Text(msg.text).font(.system(size: 14)).foregroundColor(.white)
                                    }
                                    if let tr = msg.track {
                                        HStack(spacing: 8) {
                                            Image(systemName: "play.fill").foregroundColor(vm.accentColor)
                                            Text("\(tr.title) – \(tr.artist)").font(.system(size: 12.5, weight: .semibold)).foregroundColor(.white).lineLimit(1)
                                        }
                                        .padding(8)
                                        .background(AuraPalette.surface3)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .onTapGesture { audio.playFromExternalTrack(tr) }
                                    }
                                    if !msg.jamCode.isEmpty {
                                        HStack(spacing: 6) {
                                            Image(systemName: "dot.radiowaves.left.and.right").foregroundColor(vm.accentColor)
                                            Text(msg.jamActive ? "Jam \(msg.jamCode) beitreten" : "Jam \(msg.jamCode) (beendet)")
                                                .font(.system(size: 12.5, weight: .bold))
                                                .foregroundColor(msg.jamActive ? vm.accentColor : AuraPalette.textDim)
                                        }
                                        .padding(8)
                                        .background(vm.accentColor.opacity(0.18))
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                        .onTapGesture { if msg.jamActive { vm.joinJam(msg.jamCode) } }
                                    }
                                }
                                .padding(10)
                                .background(isMe ? vm.accentColor.opacity(0.22) : AuraPalette.surface2)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(isMe ? vm.accentColor.opacity(0.45) : AuraPalette.border, lineWidth: 1))
                                if !isMe { Spacer(minLength: 48) }
                            }
                            .id(msg.id)
                        }
                    }
                    .padding(12)
                }
                .onChange(of: vm.chatMessages.count) { _ in
                    if let last = vm.chatMessages.last {
                        withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Nachricht…", text: $input)
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(AuraPalette.surface2)
                    .clipShape(Capsule())
                Button {
                    vm.sendChatText(friendId: friend.id, text: input)
                    input = ""
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.black)
                        .frame(width: 40, height: 40)
                        .background(vm.accentColor)
                        .clipShape(Circle())
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(AuraPalette.surface)
        }
        .background(AuraPalette.bg)
    }
}

struct LyricsSyncBar: View {
    let offsetSec: Double
    let autoMode: Bool
    let accent: Color
    let onShift: (Double) -> Void
    let onReset: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            Text("SYNC").font(.system(size: 10, weight: .bold)).foregroundColor(AuraPalette.textDim).padding(.horizontal, 4)
            pill("-1s") { onShift(-1.0) }
            pill("-0.2") { onShift(-0.2) }
            let sign = offsetSec > 0 ? "+" : ""
            Button(action: onReset) {
                Text("\(autoMode ? "Auto " : "")\(sign)\(String(format: "%.1f", offsetSec))s")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
            }
            pill("+0.2") { onShift(0.2) }
            pill("+1s") { onShift(1.0) }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(red: 20/255, green: 20/255, blue: 27/255).opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
    }

    private func pill(_ lbl: String, act: @escaping () -> Void) -> some View {
        Button(action: act) {
            Text(lbl)
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(AuraPalette.surface3)
                .clipShape(Capsule())
        }
    }
}

struct SyncedLyricsViewport: View {
    let track: Track?
    let lines: [LyricLine]
    let synced: Bool
    let loading: Bool
    let positionMs: Int64
    let offsetSec: Double
    let isGerman: Bool
    let accent: Color
    var compact: Bool = false
    let onSeekMs: (Int64) -> Void

    private let syncLeadSec = 0.18

    private var effectiveSec: Double { (Double(positionMs) / 1000.0) + offsetSec + syncLeadSec }

    private var activeIndex: Int {
        guard synced, !lines.isEmpty else { return -1 }
        var lo = 0, hi = lines.count - 1, ans = -1
        let eff = effectiveSec
        while lo <= hi {
            let mid = (lo + hi) >> 1
            if let s = lines[mid].sec, s <= eff {
                ans = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        if ans >= 0 && ans + 1 < lines.count,
           let cur = lines[ans].sec, let nxt = lines[ans + 1].sec {
            if (nxt - cur) > 7.5 && (eff - cur) > 6.5 { return -1 }
        }
        return ans
    }

    var body: some View {
        if track == nil {
            VStack(spacing: 10) {
                Spacer()
                Image(systemName: "mic").font(.system(size: 40)).foregroundColor(AuraPalette.textDim)
                Text(isGerman ? "Starte einen Song für Live-Lyrics" : "Start a song for live lyrics")
                    .font(.system(size: 14)).foregroundColor(AuraPalette.textSub)
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else if loading {
            VStack { Spacer(); ProgressView().tint(accent); Spacer() }.frame(maxWidth: .infinity)
        } else if lines.isEmpty {
            VStack {
                Spacer()
                Text(isGerman ? "Keine Lyrics gefunden." : "No lyrics found.")
                    .font(.system(size: 14)).foregroundColor(AuraPalette.textSub)
                Spacer()
            }
            .frame(maxWidth: .infinity)
        } else {
            let actIdx = activeIndex
            let eff = effectiveSec
            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(alignment: .leading, spacing: compact ? 14 : 18) {
                        if !synced {
                            Text(isGerman ? "SONGTEXT (OHNE ZEITSTEMPEL)" : "LYRICS (PLAIN TEXT)")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(AuraPalette.textDim)
                                .tracking(0.8)
                        }
                        ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                            let isActive = idx == actIdx
                            lyricTextView(line: line, isActive: isActive, idx: idx, actIdx: actIdx, eff: eff)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .scaleEffect(isActive ? 1.035 : 1.0, anchor: .leading)
                                .animation(.easeOut(duration: 0.2), value: isActive)
                                .onTapGesture {
                                    if let sec = line.sec {
                                        onSeekMs(Int64(max(0, (sec - offsetSec) * 1000.0)))
                                    }
                                }
                                .id(idx)
                        }
                    }
                    .padding(.top, compact ? 20 : 54)
                    .padding(.bottom, compact ? 44 : 130)
                    .padding(.horizontal, compact ? 4 : 22)
                }
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .black, location: 0.08),
                            .init(color: .black, location: 0.88),
                            .init(color: .clear, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .onChange(of: actIdx) { target in
                    if target >= 0 && target < lines.count {
                        withAnimation(.easeInOut(duration: 0.35)) {
                            proxy.scrollTo(target, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func lyricTextView(line: LyricLine, isActive: Bool, idx: Int, actIdx: Int, eff: Double) -> some View {
        if isActive && !line.words.isEmpty {
            line.words.enumerated().reduce(Text("")) { acc, pair in
                let wIdx = pair.offset
                let w = pair.element
                let nxtSec = (wIdx + 1 < line.words.count) ? line.words[wIdx + 1].sec : Double.greatestFiniteMagnitude
                let isCur = eff >= w.sec && eff < nxtSec
                let isSung = eff >= nxtSec
                let col: Color = isCur ? .white : (isSung ? .white.opacity(0.92) : .white.opacity(0.36))
                return acc + Text("\(w.text) ").foregroundColor(col)
            }
            .font(.system(size: compact ? 22 : 24, weight: .black))
            .shadow(color: accent.opacity(0.45), radius: 10)
        } else {
            let col: Color = !synced ? .white.opacity(0.88) : (isActive ? .white : (idx < actIdx ? .white.opacity(0.24) : .white.opacity(0.34)))
            Text(line.text)
                .font(.system(size: isActive ? (compact ? 22 : 24) : (compact ? 20 : 22), weight: isActive ? .black : .bold))
                .foregroundColor(col)
                .shadow(color: isActive ? .white.opacity(0.25) : .clear, radius: 12)
        }
    }
}

struct LyricsView: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        ZStack {
            Color(red: 8/255, green: 8/255, blue: 13/255)
            if let cov = audio.currentTrack?.cover, !cov.isEmpty {
                CachedCoverImage(urlString: cov, cornerRadius: 0)
                    .blur(radius: 60)
                    .opacity(0.24)
                    .ignoresSafeArea()
                LinearGradient(
                    colors: [Color.black.opacity(0.45), Color.black.opacity(0.75), AuraPalette.bg],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }

            VStack(spacing: 0) {
                if let tr = audio.currentTrack {
                    HStack(spacing: 10) {
                        CachedCoverImage(urlString: tr.cover, size: 40, cornerRadius: 8)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tr.title).font(.system(size: 14, weight: .bold)).foregroundColor(.white).lineLimit(1)
                            Text(tr.artist).font(.system(size: 11.5)).foregroundColor(AuraPalette.textSub).lineLimit(1)
                        }
                        Spacer()
                        Button { vm.loadLyricsForTrack(tr) } label: {
                            Image(systemName: "arrow.clockwise").foregroundColor(AuraPalette.textSub)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 6)
                }

                ZStack(alignment: .top) {
                    SyncedLyricsViewport(
                        track: audio.currentTrack,
                        lines: vm.lyricsLines,
                        synced: vm.lyricsSynced,
                        loading: vm.lyricsLoading,
                        positionMs: audio.positionMs,
                        offsetSec: vm.lyricsOffsetSec,
                        isGerman: vm.isGerman,
                        accent: vm.accentColor,
                        compact: false,
                        onSeekMs: { audio.seekTo(ms: $0) }
                    )
                    if vm.lyricsSynced && !vm.lyricsLines.isEmpty {
                        LyricsSyncBar(
                            offsetSec: vm.lyricsOffsetSec,
                            autoMode: vm.lyricsAutoMode,
                            accent: vm.accentColor,
                            onShift: { vm.shiftLyricsOffset($0) },
                            onReset: { vm.resetLyricsOffset() }
                        )
                        .padding(.top, 4)
                    }
                }
            }
        }
    }
}
