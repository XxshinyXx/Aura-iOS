import Foundation

final class AuraApiClient {
    static let baseUrl = "https://hausdurchsuchung.online"
    private let store: AuraStore
    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 60
        return URLSession(configuration: cfg)
    }()

    init(store: AuraStore) {
        self.store = store
    }

    private func enc(_ s: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }

    private func makeRequest(path: String, method: String = "GET", bodyData: Data? = nil, timeout: TimeInterval = 22) -> URLRequest? {
        let full = path.hasPrefix("http") ? path : "\(Self.baseUrl)\(path)"
        guard let url = URL(string: full) else { return nil }
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.httpMethod = method
        req.setValue("Aura-iOS-Native/6.2", forHTTPHeaderField: "User-Agent")
        req.setValue(store.getLanguage(), forHTTPHeaderField: "X-Lang")
        let token = store.getAuthToken()
        if !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = bodyData {
            req.httpBody = body
            req.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    private func get<T: Decodable>(_ path: String, timeout: TimeInterval = 22) async -> T? {
        guard let req = makeRequest(path: path, timeout: timeout) else { return nil }
        do {
            let (data, _) = try await session.data(for: req)
            return try? decoder.decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    private func post<B: Encodable, T: Decodable>(_ path: String, body: B, timeout: TimeInterval = 22) async -> T? {
        guard let payload = try? encoder.encode(body),
              let req = makeRequest(path: path, method: "POST", bodyData: payload, timeout: timeout) else { return nil }
        do {
            let (data, _) = try await session.data(for: req)
            return try? decoder.decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    private func postDict<T: Decodable>(_ path: String, dict: [String: Any], timeout: TimeInterval = 22) async -> T? {
        guard let payload = try? JSONSerialization.data(withJSONObject: dict),
              let req = makeRequest(path: path, method: "POST", bodyData: payload, timeout: timeout) else { return nil }
        do {
            let (data, _) = try await session.data(for: req)
            return try? decoder.decode(T.self, from: data)
        } catch {
            return nil
        }
    }

    func getHome(artists: [String], excludeKeys: [String] = []) async -> HomeFeed {
        struct HomeBody: Encodable {
            let artists: [String]
            let exclude_keys: [String]
        }
        return await post("/api/home", body: HomeBody(artists: artists, exclude_keys: excludeKeys)) ?? HomeFeed()
    }

    func getMostPlayed() async -> [Track] {
        await get("/api/most-played", timeout: 14) ?? []
    }

    func search(query: String, mode: SearchFilter = .all) async -> [Track] {
        await get("/api/search?q=\(enc(query))&mode=\(enc(mode.rawValue))", timeout: 24) ?? []
    }

    func suggest(query: String) async -> [String] {
        await get("/api/suggest?q=\(enc(query))", timeout: 4) ?? []
    }

    func previewArtists(query: String) async -> [ArtistPreview] {
        let resp: ArtistPreviewResponse? = await get("/api/artist?q=\(enc(query))&preview=1&lang=\(enc(store.getLanguage()))", timeout: 6)
        return resp?.artists ?? []
    }

    func getArtistProfile(name: String, browseId: String = "") async -> ArtistProfile {
        await get("/api/artist?q=\(enc(name))&id=\(enc(browseId))&lang=\(enc(store.getLanguage()))", timeout: 20)
            ?? ArtistProfile(error: "Connection failed")
    }

    func getAlbum(browseId: String) async -> AlbumData {
        await get("/api/album?id=\(enc(browseId))", timeout: 20) ?? AlbumData(error: "Connection failed")
    }

    func resolveStream(track: Track, fresh: Bool = false) async -> String {
        var path = "/api/stream?url=\(enc(track.targetUrl))" +
            "&source=\(enc(track.source))" +
            "&sc_url=\(enc(track.directM3u8))" +
            "&title=\(enc(track.title))" +
            "&artist=\(enc(track.artist))" +
            "&dur=\(track.duration)" +
            "&compat=m4a"
        if fresh { path += "&fresh=1" }
        let res: SimpleResponse? = await get(path, timeout: 35)
        return res?.streamUrl ?? ""
    }

    func prefetchYoutube(urls: [String]) async {
        guard !urls.isEmpty else { return }
        struct Body: Encodable { let urls: [String]; let compat: String }
        let _: SimpleResponse? = await post("/api/prefetch", body: Body(urls: Array(urls.prefix(3)), compat: "m4a"), timeout: 10)
    }

    func getLyrics(track: Track) async -> LyricsResponse {
        let path = "/api/lyrics?title=\(enc(track.title))&artist=\(enc(track.artist))&duration=\(track.duration)&url=\(enc(track.targetUrl))"
        return await get(path, timeout: 14) ?? LyricsResponse()
    }

    func getLyricsAutoSync(trackUrl: String, trackDur: Double, lyricDur: Double, firstLyric: Double) async -> AutoSyncResponse {
        let path = "/api/lyrics-autosync?url=\(enc(trackUrl))&track_dur=\(trackDur)&lyric_dur=\(lyricDur)&first_lyric=\(firstLyric)"
        return await get(path, timeout: 10) ?? AutoSyncResponse()
    }

    func login(username: String, password: String) async -> AuthResponse {
        await postDict("/api/auth/login", dict: ["username": username, "password": password], timeout: 15)
            ?? AuthResponse(error: "Network error")
    }

    func register(username: String, email: String, password: String) async -> AuthResponse {
        await postDict("/api/auth/register", dict: ["username": username, "email": email, "password": password], timeout: 15)
            ?? AuthResponse(error: "Network error")
    }

    func forgotPassword(identifier: String) async -> SimpleResponse {
        await postDict("/api/auth/forgot", dict: ["identifier": identifier], timeout: 15) ?? SimpleResponse(error: "Network error")
    }

    func resetPassword(identifier: String, code: String, newPassword: String) async -> SimpleResponse {
        await postDict("/api/auth/reset", dict: ["identifier": identifier, "code": code, "new_password": newPassword], timeout: 15)
            ?? SimpleResponse(error: "Network error")
    }

    func getMe() async -> AuthResponse {
        await get("/api/auth/me", timeout: 10) ?? AuthResponse()
    }

    func syncLibrary(likes: [Track], playlists: [UserPlaylist]) async {
        guard !store.getAuthToken().isEmpty else { return }
        struct Body: Encodable { let likes: [Track]; let playlists: [UserPlaylist] }
        let _: SimpleResponse? = await post("/api/user/sync", body: Body(likes: likes, playlists: playlists), timeout: 12)
    }

    func updateProfile(avatar: String, banner: String, bio: String, themeColor: String) async -> AuthResponse {
        await postDict("/api/user/profile", dict: ["avatar": avatar, "banner": banner, "bio": bio, "theme_color": themeColor], timeout: 12)
            ?? AuthResponse(error: "Failed")
    }

    func recordPlay(track: Track) async {
        struct Body: Encodable { let track: Track }
        let _: SimpleResponse? = await post("/api/track/play", body: Body(track: track), timeout: 6)
    }

    func updateActivity(track: Track?, playing: Bool) async {
        guard !store.getAuthToken().isEmpty else { return }
        struct Body: Encodable { let track: Track?; let playing: Bool }
        let _: SimpleResponse? = await post("/api/user/activity", body: Body(track: track, playing: playing), timeout: 6)
    }

    func createShareLink(track: Track) async -> SimpleResponse {
        struct Body: Encodable { let track: Track }
        return await post("/api/share", body: Body(track: track), timeout: 12) ?? SimpleResponse(error: "Failed")
    }

    func resolveShareId(_ id: String) async -> ShareResolveResponse {
        await get("/api/share/\(enc(id))", timeout: 12) ?? ShareResolveResponse(error: "Not found")
    }

    func importPlaylist(url: String, text: String) async -> ImportResponse {
        await postDict("/api/import", dict: ["url": url, "text": text], timeout: 45) ?? ImportResponse(error: "Failed")
    }

    func getFriends() async -> FriendsResponse {
        await get("/api/friends", timeout: 10) ?? FriendsResponse()
    }

    func sendFriendRequest(username: String) async -> SimpleResponse {
        await postDict("/api/friends/request", dict: ["username": username], timeout: 10) ?? SimpleResponse(error: "Failed")
    }

    func respondFriend(friendId: Int, action: String) async -> SimpleResponse {
        await postDict("/api/friends/respond", dict: ["friend_id": friendId, "action": action], timeout: 10) ?? SimpleResponse()
    }

    func removeFriend(friendId: Int) async -> SimpleResponse {
        await postDict("/api/friends/remove", dict: ["friend_id": friendId], timeout: 10) ?? SimpleResponse()
    }

    func getChat(friendId: Int, afterId: Int = 0) async -> ChatResponse {
        await get("/api/chat?friend_id=\(friendId)&after_id=\(afterId)", timeout: 8) ?? ChatResponse()
    }

    func sendChatMessage(receiverId: Int, text: String = "", track: Track? = nil, jamCode: String = "") async -> SimpleResponse {
        struct Body: Encodable {
            let receiver_id: Int
            let text: String?
            let track: Track?
            let jam_code: String?
        }
        return await post("/api/chat/send", body: Body(
            receiver_id: receiverId,
            text: text.isEmpty ? nil : text,
            track: track,
            jam_code: jamCode.isEmpty ? nil : jamCode
        ), timeout: 10) ?? SimpleResponse()
    }

    func createJam(track: Track?, queue: [Track], positionMs: Int64, isPlaying: Bool) async -> JamState {
        struct Body: Encodable { let track: Track?; let queue: [Track]; let position_ms: Int64; let is_playing: Bool }
        return await post("/api/jam/create", body: Body(track: track, queue: queue, position_ms: positionMs, is_playing: isPlaying), timeout: 12)
            ?? JamState(error: "Failed")
    }

    func joinJam(code: String) async -> JamState {
        await postDict("/api/jam/join", dict: ["code": code], timeout: 12) ?? JamState(error: "Failed")
    }

    func leaveJam(code: String) async {
        let _: SimpleResponse? = await postDict("/api/jam/leave", dict: ["code": code], timeout: 6)
    }

    func getJamState(code: String) async -> JamState {
        await get("/api/jam/state?code=\(enc(code))", timeout: 6) ?? JamState(error: "Ended")
    }

    func updateJamState(code: String, track: Track?, queue: [Track], isPlaying: Bool, positionMs: Int64) async {
        struct Body: Encodable { let code: String; let track: Track?; let queue: [Track]; let is_playing: Bool; let position_ms: Int64 }
        let _: SimpleResponse? = await post("/api/jam/update", body: Body(
            code: code, track: track, queue: queue, is_playing: isPlaying, position_ms: positionMs
        ), timeout: 6)
    }

    func downloadFile(urlStr: String, destURL: URL) async -> Bool {
        guard let url = URL(string: urlStr) else { return false }
        var req = URLRequest(url: url, timeoutInterval: 60)
        req.setValue("Aura-iOS-Native/6.2", forHTTPHeaderField: "User-Agent")
        do {
            let (tmpURL, resp) = try await session.download(for: req)
            guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  let attrs = try? FileManager.default.attributesOfItem(atPath: tmpURL.path),
                  let size = attrs[.size] as? NSNumber, size.int64Value > 50_000 else {
                try? FileManager.default.removeItem(at: tmpURL)
                return false
            }
            try? FileManager.default.removeItem(at: destURL)
            try FileManager.default.moveItem(at: tmpURL, to: destURL)
            return true
        } catch {
            return false
        }
    }
}
