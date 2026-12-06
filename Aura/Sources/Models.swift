import Foundation
import SwiftUI

struct Track: Codable, Identifiable, Hashable {
    var source: String = ""
    var badge: String = ""
    var title: String = ""
    var artist: String = ""
    var duration: Int = 0
    var durStr: String = ""
    var cover: String = ""
    var targetUrl: String = ""
    var ytId: String = ""
    var streamUrl: String = ""
    var directM3u8: String = ""
    var playCount: Int = 0
    var browseId: String = ""

    var id: String { uniqueKey() }

    enum CodingKeys: String, CodingKey {
        case source, badge, title, artist, duration, cover, browseId
        case durStr = "dur_str"
        case targetUrl = "target_url"
        case ytId = "yt_id"
        case streamUrl = "stream_url"
        case directM3u8 = "direct_m3u8"
        case playCount = "play_count"
    }

    init(
        source: String = "", badge: String = "", title: String = "", artist: String = "",
        duration: Int = 0, durStr: String = "", cover: String = "", targetUrl: String = "",
        ytId: String = "", streamUrl: String = "", directM3u8: String = "", playCount: Int = 0,
        browseId: String = ""
    ) {
        self.source = source
        self.badge = badge
        self.title = title
        self.artist = artist
        self.duration = duration
        self.durStr = durStr
        self.cover = cover
        self.targetUrl = targetUrl
        self.ytId = ytId
        self.streamUrl = streamUrl
        self.directM3u8 = directM3u8
        self.playCount = playCount
        self.browseId = browseId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = (try? c.decode(String.self, forKey: .source)) ?? ""
        badge = (try? c.decode(String.self, forKey: .badge)) ?? ""
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        artist = (try? c.decode(String.self, forKey: .artist)) ?? ""
        duration = (try? c.decode(Int.self, forKey: .duration)) ?? Int((try? c.decode(Double.self, forKey: .duration)) ?? 0)
        durStr = (try? c.decode(String.self, forKey: .durStr)) ?? ""
        cover = (try? c.decode(String.self, forKey: .cover)) ?? ""
        targetUrl = (try? c.decode(String.self, forKey: .targetUrl)) ?? ""
        ytId = (try? c.decode(String.self, forKey: .ytId)) ?? ""
        streamUrl = (try? c.decode(String.self, forKey: .streamUrl)) ?? ""
        directM3u8 = (try? c.decode(String.self, forKey: .directM3u8)) ?? ""
        playCount = (try? c.decode(Int.self, forKey: .playCount)) ?? 0
        browseId = (try? c.decode(String.self, forKey: .browseId)) ?? ""
    }

    func uniqueKey() -> String {
        if !targetUrl.isEmpty { return targetUrl }
        if !streamUrl.isEmpty { return streamUrl }
        return "\(source)|\(title)|\(artist)"
    }

    func formattedDuration() -> String {
        if !durStr.isEmpty { return durStr }
        if duration <= 0 { return "" }
        return String(format: "%d:%02d", duration / 60, duration % 60)
    }
}

struct HomeArtist: Codable, Identifiable, Hashable {
    var name: String = ""
    var avatar: String = ""
    var browseId: String = ""
    var id: String { "\(name)_\(browseId)" }
}

struct HomeFeed: Codable {
    var ok: Bool = false
    var forYou: [Track] = []
    var charts: [Track] = []
    var artists: [HomeArtist] = []
    var updatedAt: Int64 = 0

    enum CodingKeys: String, CodingKey {
        case ok, charts, artists
        case forYou = "for_you"
        case updatedAt = "updated_at"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        forYou = (try? c.decode([Track].self, forKey: .forYou)) ?? []
        charts = (try? c.decode([Track].self, forKey: .charts)) ?? []
        artists = (try? c.decode([HomeArtist].self, forKey: .artists)) ?? []
        updatedAt = (try? c.decode(Int64.self, forKey: .updatedAt)) ?? 0
    }
}

struct ArtistPreview: Codable, Identifiable {
    var browseId: String = ""
    var name: String = ""
    var avatar: String = ""
    var subscribers: String = ""
    var id: String { browseId.isEmpty ? name : browseId }
}

struct ArtistPreviewResponse: Codable {
    var ok: Bool = false
    var artists: [ArtistPreview] = []
}

struct AlbumCard: Codable, Identifiable {
    var browseId: String = ""
    var title: String = ""
    var year: String = ""
    var cover: String = ""
    var type: String = ""
    var id: String { browseId.isEmpty ? title : browseId }
}

struct ArtistProfile: Codable {
    var ok: Bool = false
    var error: String = ""
    var browseId: String = ""
    var name: String = ""
    var avatar: String = ""
    var subscribers: String = ""
    var bio: String = ""
    var topTracks: [Track] = []
    var albums: [AlbumCard] = []
    var related: [ArtistPreview] = []

    enum CodingKeys: String, CodingKey {
        case ok, error, browseId, name, avatar, subscribers, bio, albums, related
        case topTracks = "top_tracks"
    }

    init(error: String = "") { self.error = error }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        error = (try? c.decode(String.self, forKey: .error)) ?? ""
        browseId = (try? c.decode(String.self, forKey: .browseId)) ?? ""
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        avatar = (try? c.decode(String.self, forKey: .avatar)) ?? ""
        subscribers = (try? c.decode(String.self, forKey: .subscribers)) ?? ""
        bio = (try? c.decode(String.self, forKey: .bio)) ?? ""
        topTracks = (try? c.decode([Track].self, forKey: .topTracks)) ?? []
        albums = (try? c.decode([AlbumCard].self, forKey: .albums)) ?? []
        related = (try? c.decode([ArtistPreview].self, forKey: .related)) ?? []
    }
}

struct AlbumData: Codable {
    var ok: Bool = false
    var error: String = ""
    var browseId: String = ""
    var title: String = ""
    var artist: String = ""
    var year: String = ""
    var cover: String = ""
    var tracks: [Track] = []

    init(error: String = "") { self.error = error }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        error = (try? c.decode(String.self, forKey: .error)) ?? ""
        browseId = (try? c.decode(String.self, forKey: .browseId)) ?? ""
        title = (try? c.decode(String.self, forKey: .title)) ?? ""
        artist = (try? c.decode(String.self, forKey: .artist)) ?? ""
        year = (try? c.decode(String.self, forKey: .year)) ?? ""
        cover = (try? c.decode(String.self, forKey: .cover)) ?? ""
        tracks = (try? c.decode([Track].self, forKey: .tracks)) ?? []
    }
}

struct LyricWord: Codable, Hashable {
    var sec: Double = 0
    var text: String = ""
}

struct LyricLine: Codable, Identifiable, Hashable {
    var sec: Double? = nil
    var text: String = ""
    var words: [LyricWord] = []
    var id: String { "\(sec ?? -1)_\(text)" }

    init(sec: Double? = nil, text: String = "", words: [LyricWord] = []) {
        self.sec = sec
        self.text = text
        self.words = words
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sec = try? c.decode(Double.self, forKey: .sec)
        text = (try? c.decode(String.self, forKey: .text)) ?? ""
        words = (try? c.decode([LyricWord].self, forKey: .words)) ?? []
    }
}

struct LyricsResponse: Codable {
    var ok: Bool = false
    var synced: Bool = false
    var autoTimed: Bool = false
    var duration: Double = 0
    var source: String = ""
    var lines: [LyricLine] = []

    enum CodingKeys: String, CodingKey {
        case ok, synced, duration, source, lines
        case autoTimed = "auto_timed"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        synced = (try? c.decode(Bool.self, forKey: .synced)) ?? false
        autoTimed = (try? c.decode(Bool.self, forKey: .autoTimed)) ?? false
        duration = (try? c.decode(Double.self, forKey: .duration)) ?? 0
        source = (try? c.decode(String.self, forKey: .source)) ?? ""
        lines = (try? c.decode([LyricLine].self, forKey: .lines)) ?? []
    }
}

struct AutoSyncResponse: Codable {
    var offset: Double = 0
    var mode: String = ""
}

struct UserProfile: Codable, Identifiable {
    var id: Int = 0
    var username: String = ""
    var avatar: String = ""
    var email: String = ""
    var banner: String = ""
    var bio: String = ""
    var themeColor: String = ""

    enum CodingKeys: String, CodingKey {
        case id, username, avatar, email, banner, bio
        case themeColor = "theme_color"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(Int.self, forKey: .id)) ?? 0
        username = (try? c.decode(String.self, forKey: .username)) ?? ""
        avatar = (try? c.decode(String.self, forKey: .avatar)) ?? ""
        email = (try? c.decode(String.self, forKey: .email)) ?? ""
        banner = (try? c.decode(String.self, forKey: .banner)) ?? ""
        bio = (try? c.decode(String.self, forKey: .bio)) ?? ""
        themeColor = (try? c.decode(String.self, forKey: .themeColor)) ?? ""
    }
}

struct UserPlaylist: Codable, Identifiable {
    var id: String = ""
    var name: String = ""
    var tracks: [Track] = []
}

struct AuthResponse: Codable {
    var ok: Bool = false
    var error: String = ""
    var token: String = ""
    var user: UserProfile? = nil
    var likes: [Track] = []
    var playlists: [UserPlaylist] = []

    init(error: String = "") { self.error = error }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        error = (try? c.decode(String.self, forKey: .error)) ?? ""
        token = (try? c.decode(String.self, forKey: .token)) ?? ""
        user = try? c.decode(UserProfile.self, forKey: .user)
        likes = (try? c.decode([Track].self, forKey: .likes)) ?? []
        playlists = (try? c.decode([UserPlaylist].self, forKey: .playlists)) ?? []
    }
}

struct SimpleResponse: Codable {
    var ok: Bool = false
    var error: String = ""
    var id: String = ""
    var url: String = ""
    var streamUrl: String = ""

    enum CodingKeys: String, CodingKey {
        case ok, error, id, url
        case streamUrl = "stream_url"
    }

    init(error: String = "") { self.error = error }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        error = (try? c.decode(String.self, forKey: .error)) ?? ""
        id = (try? c.decode(String.self, forKey: .id)) ?? ""
        url = (try? c.decode(String.self, forKey: .url)) ?? ""
        streamUrl = (try? c.decode(String.self, forKey: .streamUrl)) ?? ""
    }
}

struct ShareResolveResponse: Codable {
    var ok: Bool = false
    var track: Track? = nil
    var error: String = ""
}

struct ImportResponse: Codable {
    var ok: Bool = false
    var name: String = ""
    var tracks: [Track] = []
    var error: String = ""

    init(error: String = "") { self.error = error }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        name = (try? c.decode(String.self, forKey: .name)) ?? ""
        tracks = (try? c.decode([Track].self, forKey: .tracks)) ?? []
        error = (try? c.decode(String.self, forKey: .error)) ?? ""
    }
}

struct FriendItem: Codable, Identifiable {
    var id: Int = 0
    var username: String = ""
    var avatar: String = ""
    var banner: String = ""
    var bio: String = ""
    var themeColor: String = ""
    var nowPlaying: Track? = nil
    var nowPlayingAt: Int64 = 0
    var isListening: Bool = false

    enum CodingKeys: String, CodingKey {
        case id, username, avatar, banner, bio
        case themeColor = "theme_color"
        case nowPlaying = "now_playing"
        case nowPlayingAt = "now_playing_at"
        case isListening = "is_listening"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(Int.self, forKey: .id)) ?? 0
        username = (try? c.decode(String.self, forKey: .username)) ?? ""
        avatar = (try? c.decode(String.self, forKey: .avatar)) ?? ""
        banner = (try? c.decode(String.self, forKey: .banner)) ?? ""
        bio = (try? c.decode(String.self, forKey: .bio)) ?? ""
        themeColor = (try? c.decode(String.self, forKey: .themeColor)) ?? ""
        nowPlaying = try? c.decode(Track.self, forKey: .nowPlaying)
        nowPlayingAt = (try? c.decode(Int64.self, forKey: .nowPlayingAt)) ?? 0
        isListening = (try? c.decode(Bool.self, forKey: .isListening)) ?? false
    }
}

struct FriendsResponse: Codable {
    var ok: Bool = false
    var friends: [FriendItem] = []
    var incoming: [FriendItem] = []
    var outgoing: [FriendItem] = []
}

struct ChatMessage: Codable, Identifiable {
    var id: Int = 0
    var senderId: Int = 0
    var receiverId: Int = 0
    var text: String = ""
    var track: Track? = nil
    var jamCode: String = ""
    var jamActive: Bool = false
    var createdAt: Int64 = 0

    enum CodingKeys: String, CodingKey {
        case id, text, track
        case senderId = "sender_id"
        case receiverId = "receiver_id"
        case jamCode = "jam_code"
        case jamActive = "jam_active"
        case createdAt = "created_at"
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = (try? c.decode(Int.self, forKey: .id)) ?? 0
        senderId = (try? c.decode(Int.self, forKey: .senderId)) ?? 0
        receiverId = (try? c.decode(Int.self, forKey: .receiverId)) ?? 0
        text = (try? c.decode(String.self, forKey: .text)) ?? ""
        track = try? c.decode(Track.self, forKey: .track)
        jamCode = (try? c.decode(String.self, forKey: .jamCode)) ?? ""
        jamActive = (try? c.decode(Bool.self, forKey: .jamActive)) ?? false
        createdAt = (try? c.decode(Int64.self, forKey: .createdAt)) ?? 0
    }
}

struct ChatResponse: Codable {
    var ok: Bool = false
    var messages: [ChatMessage] = []
}

struct JamMember: Codable, Identifiable {
    var id: Int = 0
    var username: String = ""
    var avatar: String = ""
}

struct JamState: Codable {
    var ok: Bool = false
    var error: String = ""
    var code: String = ""
    var hostId: Int = 0
    var hostName: String = ""
    var track: Track? = nil
    var queue: [Track] = []
    var isPlaying: Bool = false
    var positionMs: Int64 = 0
    var members: [JamMember] = []

    enum CodingKeys: String, CodingKey {
        case ok, error, code, track, queue, members
        case hostId = "host_id"
        case hostName = "host_name"
        case isPlaying = "is_playing"
        case positionMs = "position_ms"
    }

    init(error: String = "") { self.error = error }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = (try? c.decode(Bool.self, forKey: .ok)) ?? false
        error = (try? c.decode(String.self, forKey: .error)) ?? ""
        code = (try? c.decode(String.self, forKey: .code)) ?? ""
        hostId = (try? c.decode(Int.self, forKey: .hostId)) ?? 0
        hostName = (try? c.decode(String.self, forKey: .hostName)) ?? ""
        track = try? c.decode(Track.self, forKey: .track)
        queue = (try? c.decode([Track].self, forKey: .queue)) ?? []
        isPlaying = (try? c.decode(Bool.self, forKey: .isPlaying)) ?? false
        positionMs = (try? c.decode(Int64.self, forKey: .positionMs)) ?? 0
        members = (try? c.decode([JamMember].self, forKey: .members)) ?? []
    }
}

enum RepeatMode: String, Codable {
    case off, all, one
}

enum SearchFilter: String, CaseIterable {
    case all = "all"
    case youtube = "yt"
    case soundcloud = "sc"
    case deezer = "dz"

    var label: String {
        switch self {
        case .all: return "Alle"
        case .youtube: return "YouTube"
        case .soundcloud: return "SoundCloud"
        case .deezer: return "Deezer"
        }
    }
}

enum NavTab: Hashable {
    case home, search, library, friends, lyrics
}

enum AuraPalette {
    static let bg = Color(red: 7/255, green: 7/255, blue: 9/255)
    static let surface = Color(red: 17/255, green: 17/255, blue: 22/255)
    static let surface2 = Color(red: 24/255, green: 24/255, blue: 32/255)
    static let surface3 = Color(red: 35/255, green: 35/255, blue: 45/255)
    static let border = Color.white.opacity(0.09)
    static let text = Color.white
    static let textSub = Color(red: 167/255, green: 167/255, blue: 181/255)
    static let textDim = Color(red: 114/255, green: 114/255, blue: 128/255)
    static let rose = Color(red: 244/255, green: 63/255, blue: 94/255)
    static let swatches = ["#1DB954", "#3B82F6", "#A855F7", "#F43F5E", "#F59E0B", "#06B6D4", "#EC4899"]

    static func color(fromHex hex: String) -> Color {
        var c = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if c.hasPrefix("#") { c.removeFirst() }
        var rgb: UInt64 = 0
        guard Scanner(string: c).scanHexInt64(&rgb), c.count == 6 else {
            return Color(red: 29/255, green: 185/255, blue: 84/255)
        }
        return Color(
            red: Double((rgb >> 16) & 0xFF) / 255.0,
            green: Double((rgb >> 8) & 0xFF) / 255.0,
            blue: Double(rgb & 0xFF) / 255.0
        )
    }
}

struct S {
    let de: Bool
    var discover: String { de ? "Entdecken" : "Discover" }
    var search: String { de ? "Suche" : "Search" }
    var library: String { de ? "Mediathek" : "Library" }
    var friends: String { de ? "Freunde" : "Friends" }
    var lyrics: String { "Lyrics" }
    var searchHint: String { de ? "Songs, Artists, Alben suchen…" : "Search songs, artists, albums…" }
    var forYou: String { de ? "Für dich" : "Made For You" }
    var topCharts: String { de ? "Top Charts" : "Top Charts" }
    var topArtists: String { de ? "Beliebte Künstler" : "Top Artists" }
    var recentlyPlayed: String { de ? "Zuletzt gehört" : "Recently Played" }
    var likedSongs: String { de ? "Lieblingssongs" : "Liked Songs" }
    var offlineSongs: String { de ? "Offline Musik" : "Offline Music" }
    var playlists: String { "Playlists" }
    var createPlaylist: String { de ? "Neue Playlist" : "New Playlist" }
    var importPlaylist: String { de ? "Importieren" : "Import" }
    var downloadOffline: String { de ? "Offline speichern" : "Save offline" }
    var removeOffline: String { de ? "Offline löschen" : "Remove offline" }
    var addToPlaylist: String { de ? "Zur Playlist hinzufügen" : "Add to playlist" }
    var playNext: String { de ? "Als Nächstes abspielen" : "Play next" }
    var share: String { de ? "Teilen" : "Share" }
    var openArtist: String { de ? "Zum Künstler" : "View Artist" }
    var loginTitle: String { de ? "Bei Aura anmelden" : "Sign in to Aura" }
    var registerTitle: String { de ? "Aura Account erstellen" : "Create Aura Account" }
    var login: String { de ? "Anmelden" : "Sign In" }
    var register: String { de ? "Registrieren" : "Sign Up" }
    var logout: String { de ? "Abmelden" : "Sign Out" }
    var forgotPw: String { de ? "Passwort vergessen?" : "Forgot password?" }
    var profile: String { de ? "Profil & Einstellungen" : "Profile & Settings" }
    var themeColor: String { de ? "Akzentfarbe" : "Accent Color" }
    var language: String { de ? "Sprache" : "Language" }
    var noTrackPlaying: String { de ? "Starte einen Song für Live-Lyrics" : "Start a song for live lyrics" }
    var jamTitle: String { "Live Jam Session" }
    var startJam: String { de ? "Jam starten" : "Start Jam" }
    var leaveJam: String { de ? "Jam verlassen" : "Leave Jam" }
    var addFriend: String { de ? "Freund hinzufügen" : "Add Friend" }
    var noFriends: String { de ? "Noch keine Freunde – lade jemanden ein!" : "No friends yet – add someone!" }
    var loginNeeded: String { de ? "Melde dich an, um Freunde, Chat & Cloud-Sync zu nutzen." : "Sign in to use Friends, Chat & Cloud Sync." }
    var sleepTimer: String { de ? "Sleep-Timer" : "Sleep Timer" }
    var off: String { de ? "Aus" : "Off" }
    var speed: String { de ? "Geschwindigkeit" : "Playback Speed" }
    var carMode: String { de ? "Auto-Modus" : "Car Mode" }
    var queue: String { de ? "Warteschlange" : "Up Next" }
    var albums: String { de ? "Alben & EPs" : "Albums & EPs" }
    var topTracks: String { de ? "Beliebte Tracks" : "Popular Tracks" }
    var relatedArtists: String { de ? "Ähnliche Künstler" : "Fans also like" }
}
