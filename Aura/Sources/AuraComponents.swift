import SwiftUI
import UIKit

final class AuraImageCache {
    static let shared = AuraImageCache()
    private let cache = NSCache<NSString, UIImage>()
    private init() { cache.countLimit = 300 }
    func image(for key: String) -> UIImage? { cache.object(forKey: key as NSString) }
    func set(_ img: UIImage, for key: String) { cache.setObject(img, forKey: key as NSString) }
}

struct CachedCoverImage: View {
    let urlString: String
    var size: CGFloat? = nil
    var cornerRadius: CGFloat = 9
    var placeholderIcon: String = "music.note"

    @State private var uiImage: UIImage?

    var body: some View {
        ZStack {
            AuraPalette.surface3
            if let img = uiImage {
                Image(uiImage: img)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: placeholderIcon)
                    .font(.system(size: (size ?? 48) * 0.38, weight: .medium))
                    .foregroundColor(AuraPalette.textDim)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .task(id: urlString) {
            await load()
        }
    }

    private func load() async {
        guard !urlString.isEmpty, urlString.hasPrefix("http") else {
            uiImage = nil
            return
        }
        if let cached = AuraImageCache.shared.image(for: urlString) {
            uiImage = cached
            return
        }
        guard let url = URL(string: urlString) else { return }
        if let (data, _) = try? await URLSession.shared.data(from: url),
           let img = UIImage(data: data) {
            AuraImageCache.shared.set(img, for: urlString)
            uiImage = img
        }
    }
}

struct TopAuraHeader: View {
    @ObservedObject var vm: AuraViewModel

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(LinearGradient(colors: [vm.accentColor, Color(red: 21/255, green: 128/255, blue: 61/255)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 30, height: 30)
                    Image(systemName: "waveform")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.black)
                }
                Text("Aura")
                    .font(.system(size: 21, weight: .black))
                    .tracking(-0.7)
                    .foregroundColor(.white)

                if let jam = vm.activeJam {
                    Button { vm.selectTab(.friends) } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "dot.radiowaves.left.and.right")
                                .font(.system(size: 11, weight: .bold))
                            Text(jam.code)
                                .font(.system(size: 10.5, weight: .bold))
                        }
                        .foregroundColor(vm.accentColor)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(vm.accentColor.opacity(0.16))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(vm.accentColor.opacity(0.45), lineWidth: 1))
                    }
                }
            }

            Spacer()

            HStack(spacing: 7) {
                Button { vm.toggleLanguage() } label: {
                    Text(vm.isGerman ? "DE" : "EN")
                        .font(.system(size: 11, weight: .heavy))
                        .foregroundColor(AuraPalette.textSub)
                        .padding(.horizontal, 10)
                        .frame(height: 32)
                        .background(Color(red: 24/255, green: 24/255, blue: 30/255))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(AuraPalette.border, lineWidth: 1))
                }

                Button { vm.showStudioSheet = true } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(AuraPalette.textSub)
                        .frame(width: 32, height: 32)
                        .background(Color(red: 24/255, green: 24/255, blue: 30/255))
                        .clipShape(Circle())
                        .overlay(Circle().stroke(AuraPalette.border, lineWidth: 1))
                }

                Button {
                    if vm.user == nil { vm.showAuthSheet = true }
                    else { vm.showProfileSheet = true }
                } label: {
                    HStack(spacing: 6) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: [vm.accentColor, Color(red: 21/255, green: 128/255, blue: 61/255)], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 24, height: 24)
                            if let u = vm.user, !u.avatar.isEmpty, u.avatar.hasPrefix("http") {
                                CachedCoverImage(urlString: u.avatar, size: 24, cornerRadius: 12, placeholderIcon: "person.fill")
                            } else if let u = vm.user, !u.username.isEmpty {
                                Text(String(u.username.prefix(1)).uppercased())
                                    .font(.system(size: 11, weight: .black))
                                    .foregroundColor(.black)
                            } else {
                                Image(systemName: "person.fill")
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundColor(.black)
                            }
                        }
                        Text(vm.user?.username.isEmpty == false ? (vm.user?.username ?? "Account") : "Login")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                    .padding(.leading, 4)
                    .padding(.trailing, 10)
                    .frame(height: 32)
                    .background(Color(red: 24/255, green: 24/255, blue: 30/255))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(AuraPalette.border, lineWidth: 1))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }
}

struct AuraBottomDock: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        VStack(spacing: 0) {
            if let cur = audio.currentTrack {
                MiniPlayerBar(track: cur, vm: vm, audio: audio)
            }

            Rectangle()
                .fill(Color.white.opacity(0.06))
                .frame(height: 0.8)

            HStack(spacing: 0) {
                tabBtn(.home, icon: "house", label: vm.strings.discover)
                tabBtn(.search, icon: "magnifyingglass", label: vm.strings.search)
                tabBtn(.library, icon: "books.vertical", label: vm.strings.library)
                tabBtn(.friends, icon: "person.2", label: vm.strings.friends)
                tabBtn(.lyrics, icon: "mic", label: vm.strings.lyrics)
            }
            .frame(height: 56)
            .padding(.horizontal, 6)
            .background(AuraPalette.bg)
        }
        .background(AuraPalette.bg.ignoresSafeArea(edges: .bottom))
    }

    private func tabBtn(_ tab: NavTab, icon: String, label: String) -> some View {
        let active = vm.selectedTab == tab && vm.subRoute == .none
        return Button {
            vm.selectTab(tab)
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: active ? .bold : .medium))
                    .foregroundColor(active ? vm.accentColor : Color(red: 124/255, green: 124/255, blue: 136/255))
                Text(label)
                    .font(.system(size: 10.5, weight: active ? .bold : .semibold))
                    .foregroundColor(active ? .white : Color(red: 124/255, green: 124/255, blue: 136/255))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
    }
}

struct MiniPlayerBar: View {
    let track: Track
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        let progress = audio.durationMs > 0 ? min(1, max(0, Double(audio.positionMs) / Double(audio.durationMs))) : 0
        let liked = vm.isLiked(track)

        VStack(spacing: 0) {
            HStack(spacing: 10) {
                CachedCoverImage(urlString: track.cover, size: 44, cornerRadius: 8)
                    .shadow(color: .black.opacity(0.45), radius: 6, y: 3)

                VStack(alignment: .leading, spacing: 1) {
                    Text(track.title)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    Text(track.artist)
                        .font(.system(size: 11.5))
                        .foregroundColor(AuraPalette.textSub)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                Button { vm.toggleLike(track) } label: {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 17))
                        .foregroundColor(liked ? vm.accentColor : AuraPalette.textSub)
                        .frame(width: 32, height: 32)
                }

                Button { audio.togglePlayPause() } label: {
                    ZStack {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 34, height: 34)
                        if audio.isBuffering {
                            ProgressView()
                                .tint(.black)
                                .scaleEffect(0.72)
                        } else {
                            Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.black)
                        }
                    }
                }

                Button { audio.next() } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 15))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 32)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture {
                vm.showFullPlayer = true
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.white.opacity(0.08))
                    Rectangle()
                        .fill(vm.accentColor)
                        .frame(width: geo.size.width * progress)
                }
            }
            .frame(height: 2.5)
        }
        .background(Color(red: 28/255, green: 28/255, blue: 36/255).opacity(0.96))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .shadow(color: .black.opacity(0.55), radius: 14, y: 6)
    }
}

struct TrackRow: View {
    let track: Track
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer
    var indexBadge: Int? = nil
    var removablePlaylistId: String? = nil
    var trackIndexInPlaylist: Int = -1
    let onPlay: () -> Void

    var body: some View {
        let isCur = audio.currentTrack?.uniqueKey() == track.uniqueKey()
        let isLiked = vm.isLiked(track)
        let isOffline = vm.offlineKeys.contains(track.uniqueKey())
        let isDownloading = vm.downloadingKeys.contains(track.uniqueKey())
        let badgeTxt = track.badge.isEmpty ? String(track.source.prefix(2)).uppercased() : track.badge

        HStack(spacing: 12) {
            if let num = indexBadge {
                Text("\(num)")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(isCur ? vm.accentColor : AuraPalette.textDim)
                    .frame(width: 24, alignment: .leading)
            }

            ZStack {
                CachedCoverImage(urlString: track.cover, size: 48, cornerRadius: 9)
                if isCur && audio.isPlaying {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.black.opacity(0.52))
                        .frame(width: 48, height: 48)
                    Image(systemName: "waveform")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(vm.accentColor)
                }
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title.isEmpty ? "Untitled" : track.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(isCur ? vm.accentColor : .white)
                    .lineLimit(1)

                HStack(spacing: 5) {
                    if !badgeTxt.isEmpty {
                        Text(badgeTxt)
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(AuraPalette.textDim)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color(red: 31/255, green: 31/255, blue: 40/255))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    }
                    if isOffline {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(vm.accentColor)
                    } else if isDownloading {
                        ProgressView().scaleEffect(0.65).tint(vm.accentColor)
                    }
                    let meta = [track.artist, track.formattedDuration()].filter { !$0.isEmpty }.joined(separator: " • ")
                    Text(meta)
                        .font(.system(size: 12))
                        .foregroundColor(AuraPalette.textSub)
                        .lineLimit(1)
                }
            }

            Spacer()

            Button { vm.toggleLike(track) } label: {
                Image(systemName: isLiked ? "heart.fill" : "heart")
                    .font(.system(size: 17))
                    .foregroundColor(isLiked ? vm.accentColor : AuraPalette.textDim)
                    .frame(width: 32, height: 32)
            }

            Menu {
                Button { audio.addTrackToQueueNext(track); vm.showToast(vm.strings.playNext) } label: {
                    Label(vm.strings.playNext, systemImage: "text.line.first.and.arrowtriangle.forward")
                }
                Button { vm.trackForPlaylistSheet = track } label: {
                    Label(vm.strings.addToPlaylist, systemImage: "text.badge.plus")
                }
                Button { vm.toggleOfflineDownload(track) } label: {
                    Label(isOffline ? vm.strings.removeOffline : vm.strings.downloadOffline, systemImage: isOffline ? "trash" : "arrow.down.circle")
                }
                if !track.artist.isEmpty {
                    Button { vm.openArtist(name: track.artist) } label: {
                        Label(vm.strings.openArtist, systemImage: "person")
                    }
                }
                Button { vm.trackForShareSheet = track } label: {
                    Label(vm.strings.share, systemImage: "square.and.arrow.up")
                }
                if let plId = removablePlaylistId, trackIndexInPlaylist >= 0 {
                    Button(role: .destructive) {
                        vm.removeTrackFromPlaylist(playlistId: plId, index: trackIndexInPlaylist)
                    } label: {
                        Label(vm.isGerman ? "Aus Playlist entfernen" : "Remove from playlist", systemImage: "trash")
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(AuraPalette.textSub)
                    .frame(width: 32, height: 32)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(isCur ? vm.accentColor.opacity(0.12) : Color.clear)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .contentShape(Rectangle())
        .onTapGesture(perform: onPlay)
    }
}

struct HomeTrackCard: View {
    let track: Track
    let isCurrent: Bool
    let accent: Color
    let onTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            ZStack(alignment: .bottomTrailing) {
                CachedCoverImage(urlString: track.cover, size: 130, cornerRadius: 9)
                ZStack {
                    Circle().fill(accent).frame(width: 30, height: 30)
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.black)
                }
                .padding(7)
                .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
            }
            Text(track.title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(isCurrent ? accent : .white)
                .lineLimit(1)
            Text(track.artist)
                .font(.system(size: 11.5))
                .foregroundColor(AuraPalette.textSub)
                .lineLimit(1)
        }
        .frame(width: 148)
        .padding(9)
        .background(Color(red: 21/255, green: 21/255, blue: 28/255))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(isCurrent ? accent.opacity(0.55) : AuraPalette.border, lineWidth: 1)
        )
        .onTapGesture(perform: onTap)
    }
}
