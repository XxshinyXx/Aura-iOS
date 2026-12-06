import SwiftUI

struct HomeView: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    private var vibes: [String] {
        vm.isGerman
            ? ["Deutschrap", "Late Night", "Workout", "Chill Vibes", "Phonk", "Lo-Fi Beats", "Trap"]
            : ["Hip-Hop", "Late Night", "Workout", "Chill Vibes", "Phonk", "Lo-Fi Beats", "Trap"]
    }

    private var greeting: String {
        let h = Calendar.current.component(.hour, from: Date())
        let base = h < 12 ? (vm.isGerman ? "Guten Morgen" : "Good Morning")
            : (h < 18 ? (vm.isGerman ? "Guten Tag" : "Good Afternoon") : (vm.isGerman ? "Guten Abend" : "Good Evening"))
        if let u = vm.user?.username, !u.isEmpty { return "\(base), \(u)" }
        return base
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(greeting)
                        .font(.system(size: 22, weight: .black))
                        .foregroundColor(.white)
                    Spacer()
                    Button { vm.loadHome(force: true) } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(AuraPalette.textSub)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)

                HStack(spacing: 8) {
                    quickTile(
                        title: vm.strings.likedSongs,
                        colors: [Color(red: 69/255, green: 10/255, blue: 245/255), Color(red: 142/255, green: 142/255, blue: 229/255)],
                        icon: "heart.fill"
                    ) { vm.subRoute = .likesDetail }

                    quickTile(
                        title: vm.strings.offlineSongs,
                        colors: [Color(red: 15/255, green: 118/255, blue: 110/255), vm.accentColor],
                        icon: "arrow.down.circle.fill"
                    ) { vm.subRoute = .offlineDetail }
                }
                .padding(.horizontal, 16)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(vibes, id: \.self) { v in
                            Button { vm.performSearch(v) } label: {
                                Text(v)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .background(AuraPalette.surface2)
                                    .clipShape(Capsule())
                                    .overlay(Capsule().stroke(AuraPalette.border, lineWidth: 1))
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }

                if vm.isHomeLoading && vm.forYouTracks.isEmpty {
                    HStack { Spacer(); ProgressView().tint(vm.accentColor); Spacer() }
                        .padding(.vertical, 36)
                }

                if !vm.recentlyPlayed.isEmpty {
                    sectionTitle(vm.strings.recentlyPlayed)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(vm.recentlyPlayed.prefix(12).enumerated()), id: \.element.id) { idx, tr in
                                HomeTrackCard(track: tr, isCurrent: audio.currentTrack?.uniqueKey() == tr.uniqueKey(), accent: vm.accentColor) {
                                    audio.playTrack(index: idx, newQueue: vm.recentlyPlayed)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                if !vm.forYouTracks.isEmpty {
                    sectionTitle(vm.strings.forYou)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(Array(vm.forYouTracks.enumerated()), id: \.element.id) { idx, tr in
                                HomeTrackCard(track: tr, isCurrent: audio.currentTrack?.uniqueKey() == tr.uniqueKey(), accent: vm.accentColor) {
                                    audio.playTrack(index: idx, newQueue: vm.forYouTracks)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                if !vm.topArtists.isEmpty {
                    sectionTitle(vm.strings.topArtists)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(vm.topArtists) { art in
                                VStack(spacing: 6) {
                                    CachedCoverImage(urlString: art.avatar, size: 80, cornerRadius: 40, placeholderIcon: "person.fill")
                                        .overlay(Circle().stroke(AuraPalette.border, lineWidth: 1.5))
                                    Text(art.name)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                }
                                .frame(width: 88)
                                .onTapGesture {
                                    vm.openArtist(name: art.name, browseId: art.browseId)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }

                if !vm.chartTracks.isEmpty {
                    sectionTitle(vm.strings.topCharts)
                    VStack(spacing: 2) {
                        ForEach(Array(vm.chartTracks.enumerated()), id: \.element.id) { idx, tr in
                            TrackRow(track: tr, vm: vm, audio: audio, indexBadge: idx + 1) {
                                audio.playTrack(index: idx, newQueue: vm.chartTracks)
                            }
                        }
                    }
                }
            }
            .padding(.bottom, 120)
        }
    }

    private func sectionTitle(_ t: String) -> some View {
        Text(t)
            .font(.system(size: 18, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 16)
    }

    private func quickTile(title: String, colors: [Color], icon: String, onTap: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            ZStack {
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    .frame(width: 52, height: 52)
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundColor(.white)
            }
            Text(title)
                .font(.system(size: 12.5, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(2)
            Spacer(minLength: 4)
        }
        .frame(height: 52)
        .background(Color(red: 27/255, green: 27/255, blue: 34/255))
        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        .onTapGesture(perform: onTap)
    }
}

struct SearchView: View {
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    private let browseCategories: [(String, Color, Color)] = [
        ("Deutschrap", Color(red: 220/255, green: 38/255, blue: 38/255), Color(red: 153/255, green: 27/255, blue: 27/255)),
        ("Late Night", Color(red: 79/255, green: 70/255, blue: 229/255), Color(red: 49/255, green: 46/255, blue: 129/255)),
        ("Workout", Color(red: 234/255, green: 88/255, blue: 12/255), Color(red: 154/255, green: 52/255, blue: 18/255)),
        ("Chill Vibes", Color(red: 13/255, green: 148/255, blue: 136/255), Color(red: 17/255, green: 94/255, blue: 89/255)),
        ("Phonk", Color(red: 147/255, green: 51/255, blue: 234/255), Color(red: 88/255, green: 28/255, blue: 135/255)),
        ("Lo-Fi Beats", Color(red: 37/255, green: 99/255, blue: 235/255), Color(red: 30/255, green: 58/255, blue: 138/255))
    ]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(AuraPalette.textSub)
                TextField(vm.strings.searchHint, text: Binding(
                    get: { vm.searchQuery },
                    set: { vm.onSearchQueryChange($0) }
                ))
                .foregroundColor(.white)
                .submitLabel(.search)
                .onSubmit { vm.performSearch() }

                if !vm.searchQuery.isEmpty {
                    Button { vm.clearSearch() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(AuraPalette.textSub)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(AuraPalette.surface2)
            .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).stroke(AuraPalette.border, lineWidth: 1))
            .padding(.horizontal, 16)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(SearchFilter.allCases, id: \.self) { f in
                        let sel = vm.searchFilter == f
                        Button {
                            vm.searchFilter = f
                            if !vm.searchQuery.isEmpty { vm.performSearch() }
                        } label: {
                            Text(f == .all ? (vm.isGerman ? "Alle" : "All") : f.label)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(sel ? .black : AuraPalette.textSub)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 6)
                                .background(sel ? vm.accentColor : AuraPalette.surface2)
                                .clipShape(Capsule())
                        }
                    }
                }
                .padding(.horizontal, 16)
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if !vm.searchSuggestions.isEmpty {
                        ForEach(vm.searchSuggestions, id: \.self) { sug in
                            Button { vm.performSearch(sug) } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "magnifyingglass").foregroundColor(AuraPalette.textDim)
                                    Text(sug).foregroundColor(.white).font(.system(size: 14.5))
                                    Spacer()
                                }
                                .padding(.horizontal, 18)
                                .padding(.vertical, 8)
                            }
                        }
                    }

                    if vm.isSearching {
                        HStack { Spacer(); ProgressView().tint(vm.accentColor); Spacer() }.padding(.vertical, 36)
                    } else if vm.searchResults.isEmpty && vm.searchQuery.isEmpty {
                        if !vm.searchHistory.isEmpty {
                            Text(vm.isGerman ? "Letzte Suchen" : "Recent Searches")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 16)
                            ForEach(vm.searchHistory, id: \.self) { q in
                                HStack {
                                    Button { vm.performSearch(q) } label: {
                                        HStack(spacing: 10) {
                                            Image(systemName: "clock.arrow.circlepath").foregroundColor(AuraPalette.textDim)
                                            Text(q).foregroundColor(.white).font(.system(size: 14))
                                            Spacer()
                                        }
                                    }
                                    Button { vm.removeSearchHistory(q) } label: {
                                        Image(systemName: "xmark").font(.system(size: 12)).foregroundColor(AuraPalette.textDim)
                                    }
                                }
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                            }
                        }

                        Text(vm.isGerman ? "Entdecken" : "Browse All")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 16)
                            .padding(.top, 6)

                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                            ForEach(browseCategories, id: \.0) { cat in
                                ZStack(alignment: .topLeading) {
                                    LinearGradient(colors: [cat.1, cat.2], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    Text(cat.0)
                                        .font(.system(size: 15.5, weight: .black))
                                        .foregroundColor(.white)
                                        .padding(12)
                                }
                                .frame(height: 88)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                                .onTapGesture { vm.performSearch(cat.0) }
                            }
                        }
                        .padding(.horizontal, 16)
                    } else {
                        if !vm.searchArtistPreviews.isEmpty {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 10) {
                                    ForEach(vm.searchArtistPreviews) { art in
                                        HStack(spacing: 10) {
                                            CachedCoverImage(urlString: art.avatar, size: 44, cornerRadius: 22, placeholderIcon: "person.fill")
                                            VStack(alignment: .leading) {
                                                Text(art.name).font(.system(size: 13.5, weight: .bold)).foregroundColor(.white)
                                                if !art.subscribers.isEmpty {
                                                    Text(art.subscribers).font(.system(size: 11)).foregroundColor(AuraPalette.textSub)
                                                }
                                            }
                                        }
                                        .padding(10)
                                        .background(AuraPalette.surface2)
                                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                                        .onTapGesture { vm.openArtist(name: art.name, browseId: art.browseId) }
                                    }
                                }
                                .padding(.horizontal, 16)
                            }
                        }

                        ForEach(Array(vm.searchResults.enumerated()), id: \.element.id) { idx, tr in
                            TrackRow(track: tr, vm: vm, audio: audio) {
                                audio.playTrack(index: idx, newQueue: vm.searchResults)
                            }
                        }
                    }
                }
                .padding(.bottom, 120)
            }
        }
        .padding(.top, 4)
    }
}

struct ArtistDetailView: View {
    let name: String
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer
    @State private var bioExpanded = false

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 12) {
                    Button { vm.goBackFromSubRoute() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Circle())
                    }

                    HStack(spacing: 14) {
                        CachedCoverImage(urlString: vm.artistProfile?.avatar ?? "", size: 86, cornerRadius: 43, placeholderIcon: "person.fill")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(vm.artistProfile?.name.isEmpty == false ? (vm.artistProfile?.name ?? name) : name)
                                .font(.system(size: 22, weight: .black))
                                .foregroundColor(.white)
                            if let sub = vm.artistProfile?.subscribers, !sub.isEmpty {
                                Text(sub).font(.system(size: 12.5)).foregroundColor(AuraPalette.textSub)
                            }
                            if let tracks = vm.artistProfile?.topTracks, !tracks.isEmpty {
                                Button { audio.playTrack(index: 0, newQueue: tracks) } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "play.fill")
                                        Text("Play")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 7)
                                    .background(vm.accentColor)
                                    .clipShape(Capsule())
                                }
                                .padding(.top, 4)
                            }
                        }
                    }

                    if let bio = vm.artistProfile?.bio, !bio.isEmpty {
                        Text(bio)
                            .font(.system(size: 12.5))
                            .foregroundColor(AuraPalette.textSub)
                            .lineLimit(bioExpanded ? nil : 3)
                            .onTapGesture { bioExpanded.toggle() }
                    }
                }
                .padding(16)
                .background(LinearGradient(colors: [vm.accentColor.opacity(0.22), AuraPalette.bg], startPoint: .top, endPoint: .bottom))

                if vm.isArtistLoading {
                    HStack { Spacer(); ProgressView().tint(vm.accentColor); Spacer() }.padding(.vertical, 32)
                } else if let prof = vm.artistProfile {
                    if !prof.topTracks.isEmpty {
                        Text(vm.strings.topTracks).font(.system(size: 18, weight: .bold)).foregroundColor(.white).padding(.horizontal, 16)
                        ForEach(Array(prof.topTracks.enumerated()), id: \.element.id) { idx, tr in
                            TrackRow(track: tr, vm: vm, audio: audio, indexBadge: idx + 1) {
                                audio.playTrack(index: idx, newQueue: prof.topTracks)
                            }
                        }
                    }

                    if !prof.albums.isEmpty {
                        Text(vm.strings.albums).font(.system(size: 18, weight: .bold)).foregroundColor(.white).padding(.horizontal, 16)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(prof.albums) { alb in
                                    VStack(alignment: .leading, spacing: 5) {
                                        CachedCoverImage(urlString: alb.cover, size: 120, cornerRadius: 9, placeholderIcon: "opticaldisc")
                                        Text(alb.title).font(.system(size: 13, weight: .semibold)).foregroundColor(.white).lineLimit(1)
                                        Text([alb.year, alb.type].filter { !$0.isEmpty }.joined(separator: " • "))
                                            .font(.system(size: 11)).foregroundColor(AuraPalette.textSub).lineLimit(1)
                                    }
                                    .frame(width: 120)
                                    .padding(8)
                                    .background(AuraPalette.surface2)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                    .onTapGesture { vm.openAlbum(browseId: alb.browseId, titleHint: alb.title, coverHint: alb.cover) }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }

                    if !prof.related.isEmpty {
                        Text(vm.strings.relatedArtists).font(.system(size: 18, weight: .bold)).foregroundColor(.white).padding(.horizontal, 16)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(prof.related) { rel in
                                    VStack(spacing: 6) {
                                        CachedCoverImage(urlString: rel.avatar, size: 70, cornerRadius: 35, placeholderIcon: "person.fill")
                                        Text(rel.name).font(.system(size: 12)).foregroundColor(.white).lineLimit(1)
                                    }
                                    .frame(width: 82)
                                    .onTapGesture { vm.openArtist(name: rel.name, browseId: rel.browseId) }
                                }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }
            }
            .padding(.bottom, 120)
        }
        .background(AuraPalette.bg)
    }
}

struct AlbumDetailView: View {
    let titleHint: String
    let coverHint: String
    @ObservedObject var vm: AuraViewModel
    @ObservedObject var audio: AuraAudioPlayer

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 12) {
                    Button { vm.goBackFromSubRoute() } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 36, height: 36)
                            .background(Color.white.opacity(0.1))
                            .clipShape(Circle())
                    }
                    HStack(spacing: 14) {
                        let cov = (vm.albumData?.cover.isEmpty == false ? vm.albumData?.cover : coverHint) ?? ""
                        CachedCoverImage(urlString: cov, size: 100, cornerRadius: 12, placeholderIcon: "opticaldisc")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(vm.albumData?.title.isEmpty == false ? (vm.albumData?.title ?? titleHint) : titleHint)
                                .font(.system(size: 20, weight: .black)).foregroundColor(.white)
                            if let a = vm.albumData?.artist, !a.isEmpty {
                                Text(a).font(.system(size: 13.5)).foregroundColor(AuraPalette.textSub)
                            }
                            if let tracks = vm.albumData?.tracks, !tracks.isEmpty {
                                Button { audio.playTrack(index: 0, newQueue: tracks) } label: {
                                    HStack(spacing: 5) {
                                        Image(systemName: "play.fill"); Text("Play")
                                    }
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.black)
                                    .padding(.horizontal, 16).padding(.vertical, 7)
                                    .background(vm.accentColor).clipShape(Capsule())
                                }
                                .padding(.top, 4)
                            }
                        }
                    }
                }
                .padding(16)
                .background(LinearGradient(colors: [vm.accentColor.opacity(0.2), AuraPalette.bg], startPoint: .top, endPoint: .bottom))

                if vm.isAlbumLoading {
                    HStack { Spacer(); ProgressView().tint(vm.accentColor); Spacer() }.padding(.vertical, 32)
                } else if let alb = vm.albumData {
                    ForEach(Array(alb.tracks.enumerated()), id: \.element.id) { idx, tr in
                        TrackRow(track: tr, vm: vm, audio: audio, indexBadge: idx + 1) {
                            audio.playTrack(index: idx, newQueue: alb.tracks)
                        }
                    }
                }
            }
            .padding(.bottom, 120)
        }
        .background(AuraPalette.bg)
    }
}
