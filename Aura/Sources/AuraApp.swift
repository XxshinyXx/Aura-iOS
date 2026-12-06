import SwiftUI

@main
struct AuraApp: App {
    @StateObject private var vm = AuraViewModel()

    var body: some Scene {
        WindowGroup {
            AuraRootView(vm: vm, audio: vm.audio)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    vm.handleDeepLink(url)
                }
        }
    }
}

struct AuraRootView: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    private var isInChat: Bool {
        if case .chat = vm.subRoute { return true }
        return false
    }

    var body: some View {
        ZStack {
            AuraPalette.bg.ignoresSafeArea()

            VStack(spacing: 0) {
                if !isInChat {
                    TopAuraHeader(vm: vm)
                }

                Group {
                    switch vm.subRoute {
                    case let .artist(name, _):
                        ArtistDetailView(name: name, vm: vm, audio: audio)
                    case let .album(_, titleHint, coverHint):
                        AlbumDetailView(titleHint: titleHint, coverHint: coverHint, vm: vm, audio: audio)
                    case .likesDetail:
                        LibraryDetailView(title: vm.strings.likedSongs, tracks: vm.likes, vm: vm, audio: audio)
                    case .offlineDetail:
                        LibraryDetailView(title: vm.strings.offlineSongs, tracks: vm.offlineTracks, vm: vm, audio: audio)
                    case let .playlistDetail(pid):
                        let pl = vm.playlists.first { $0.id == pid }
                        LibraryDetailView(title: pl?.name ?? "Playlist", tracks: pl?.tracks ?? [], playlistId: pl?.id, vm: vm, audio: audio)
                    case let .chat(friend):
                        ChatView(friend: friend, vm: vm, audio: audio)
                    case .none:
                        switch vm.selectedTab {
                        case .home: HomeView(vm: vm, audio: audio)
                        case .search: SearchView(vm: vm, audio: audio)
                        case .library: LibraryView(vm: vm)
                        case .friends: FriendsView(vm: vm, audio: audio)
                        case .lyrics: LyricsView(vm: vm, audio: audio)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if !isInChat {
                    AuraBottomDock(vm: vm, audio: audio)
                }
            }

            if vm.showFullPlayer && audio.currentTrack != nil {
                FullPlayerOverlay(vm: vm, audio: audio)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
            }

            if vm.showCarMode {
                CarModeOverlay(vm: vm, audio: audio)
                    .transition(.opacity)
                    .zIndex(30)
            }

            if let toast = vm.toastMessage, !toast.isEmpty {
                VStack {
                    Text(toast)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(AuraPalette.surface2)
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(vm.accentColor.opacity(0.55), lineWidth: 1))
                        .padding(.top, 58)
                    Spacer()
                }
                .zIndex(50)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.88), value: vm.showFullPlayer)
        .sheet(isPresented: $vm.showStudioSheet) { StudioTimerSheet(vm: vm, audio: audio) }
        .sheet(isPresented: $vm.showQueueSheet) { QueueSheet(vm: vm, audio: audio) }
        .sheet(isPresented: $vm.showAuthSheet) { AuthSheet(vm: vm) }
        .sheet(isPresented: $vm.showProfileSheet) { ProfileSettingsSheet(vm: vm) }
        .sheet(item: $vm.trackForPlaylistSheet) { tr in PlaylistPickerSheet(track: tr, vm: vm) }
        .sheet(item: $vm.trackForShareSheet) { tr in ShareSheet(track: tr, vm: vm) }
        .sheet(isPresented: $vm.showNewPlaylistDialog) { CreatePlaylistSheet(vm: vm) }
        .sheet(isPresented: $vm.showImportDialog) { ImportPlaylistSheet(vm: vm) }
        .sheet(item: $vm.selectedFriendModal) { fr in FriendProfileSheet(friend: fr, vm: vm) }
    }
}
