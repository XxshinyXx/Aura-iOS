import Foundation
import CryptoKit

final class AuraStore {
    private let defaults = UserDefaults.standard
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    func getLanguage() -> String {
        if let saved = defaults.string(forKey: "aura_lang"), saved == "de" || saved == "en" {
            return saved
        }
        return Locale.preferredLanguages.first?.lowercased().hasPrefix("de") == true ? "de" : "en"
    }

    func setLanguage(_ lang: String) {
        defaults.set(lang.lowercased() == "en" ? "en" : "de", forKey: "aura_lang")
    }

    func isGerman() -> Bool { getLanguage() == "de" }

    func getAuthToken() -> String { defaults.string(forKey: "auth_token") ?? "" }
    func setAuthToken(_ token: String) { defaults.set(token, forKey: "auth_token") }

    func getUser() -> UserProfile? {
        guard let data = defaults.data(forKey: "current_user") else { return nil }
        return try? decoder.decode(UserProfile.self, from: data)
    }

    func setUser(_ user: UserProfile?) {
        if let user = user, let data = try? encoder.encode(user) {
            defaults.set(data, forKey: "current_user")
        } else {
            defaults.removeObject(forKey: "current_user")
        }
    }

    func getAccentHex() -> String { defaults.string(forKey: "accent_color") ?? "#1DB954" }
    func setAccentHex(_ hex: String) { defaults.set(hex, forKey: "accent_color") }

    func getLikes() -> [Track] { readCodable("guest_likes") ?? [] }
    func setLikes(_ list: [Track]) { writeCodable("guest_likes", list) }

    func getPlaylists() -> [UserPlaylist] { readCodable("guest_playlists") ?? [] }
    func setPlaylists(_ list: [UserPlaylist]) { writeCodable("guest_playlists", list) }

    func getSearchHistory() -> [String] { defaults.stringArray(forKey: "search_history") ?? [] }

    func addSearchHistory(_ q: String) {
        let clean = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        let updated = ([clean] + getSearchHistory().filter { $0.caseInsensitiveCompare(clean) != .orderedSame }).prefix(12)
        defaults.set(Array(updated), forKey: "search_history")
    }

    func removeSearchHistory(_ q: String) {
        let updated = getSearchHistory().filter { $0.caseInsensitiveCompare(q) != .orderedSame }
        defaults.set(updated, forKey: "search_history")
    }

    func getRecentlyPlayed() -> [Track] { readCodable("recently_played") ?? [] }

    func recordRecentlyPlayed(_ track: Track) {
        let k = track.uniqueKey()
        let updated = Array(([track] + getRecentlyPlayed().filter { $0.uniqueKey() != k }).prefix(25))
        writeCodable("recently_played", updated)
    }

    func getOfflineTracks() -> [Track] { readCodable("offline_tracks") ?? [] }

    func addOfflineTrackMeta(_ track: Track) {
        let k = track.uniqueKey()
        let updated = [track] + getOfflineTracks().filter { $0.uniqueKey() != k }
        writeCodable("offline_tracks", updated)
    }

    func removeOfflineTrackMeta(_ trackKey: String) {
        let updated = getOfflineTracks().filter { $0.uniqueKey() != trackKey }
        writeCodable("offline_tracks", updated)
    }

    func offlineFileURL(forKey trackKey: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("offline", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir.appendingPathComponent("\(md5Hex(trackKey)).m4a")
    }

    func isTrackOffline(_ trackKey: String) -> Bool {
        let url = offlineFileURL(forKey: trackKey)
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let size = attrs[.size] as? NSNumber else { return false }
        return size.int64Value > 50_000
    }

    func deleteOfflineFile(_ trackKey: String) {
        let url = offlineFileURL(forKey: trackKey)
        try? FileManager.default.removeItem(at: url)
        removeOfflineTrackMeta(trackKey)
    }

    func getLyricOffset(_ trackKey: String) -> Double? {
        let key = "lyric_off_\(md5Hex(trackKey))"
        guard defaults.object(forKey: key) != nil else { return nil }
        return defaults.double(forKey: key)
    }

    func setLyricOffset(_ trackKey: String, offsetSec: Double?) {
        let key = "lyric_off_\(md5Hex(trackKey))"
        if let val = offsetSec { defaults.set(val, forKey: key) }
        else { defaults.removeObject(forKey: key) }
    }

    private func md5Hex(_ s: String) -> String {
        let digest = Insecure.MD5.hash(data: Data(s.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func readCodable<T: Codable>(_ key: String) -> T? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func writeCodable<T: Codable>(_ key: String, _ value: T) {
        if let data = try? encoder.encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}
