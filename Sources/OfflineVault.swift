import Combine
import Foundation

@MainActor
final class OfflineVault: ObservableObject {
    @Published var offlineTracks: [Track] = []
    @Published var likedTracks: [Track] = []
    @Published var downloadingIds: Set<String> = []
    @Published var statusMessage: String?

    private let fileManager = FileManager.default
    private var fileMap: [String: String] = [:]

    private var docsDir: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var vaultDir: URL {
        let dir = docsDir.appendingPathComponent("OfflineVault", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    private var offlineMetaURL: URL { docsDir.appendingPathComponent("offline_tracks.json") }
    private var likedMetaURL: URL { docsDir.appendingPathComponent("liked_tracks.json") }
    private var fileMapURL: URL { docsDir.appendingPathComponent("offline_files.json") }

    init() {
        loadSavedState()
    }

    func localFileURL(for track: Track) -> URL? {
        guard let name = fileMap[track.id] else { return nil }
        let url = vaultDir.appendingPathComponent(name)
        return fileManager.fileExists(atPath: url.path) ? url : nil
    }

    func isDownloaded(_ track: Track) -> Bool {
        localFileURL(for: track) != nil
    }

    func isLiked(_ track: Track) -> Bool {
        likedTracks.contains { $0.id == track.id }
    }

    func toggleLike(_ track: Track) {
        if let idx = likedTracks.firstIndex(where: { $0.id == track.id }) {
            likedTracks.remove(at: idx)
        } else {
            likedTracks.insert(track, at: 0)
        }
        persist()
    }

    func download(_ track: Track) async {
        guard track.isDownloadable, !isDownloaded(track), !downloadingIds.contains(track.id) else { return }
        downloadingIds.insert(track.id)
        defer { downloadingIds.remove(track.id) }

        guard let resolvedURL = await MusicAPI.shared.resolvePlayableURL(for: track) else {
            statusMessage = "Could not resolve download link for \(track.title)."
            return
        }

        var req = URLRequest(url: resolvedURL)
        req.timeoutInterval = 45
        req.setValue("BEAT-XR-iOS/1.1", forHTTPHeaderField: "User-Agent")

        do {
            let (tmpURL, response) = try await URLSession.shared.download(for: req)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                statusMessage = "Download failed for \(track.title)."
                return
            }
            let mime = (http.mimeType ?? "").lowercased()
            if mime.contains("html") || mime.contains("json") || mime.contains("xml") || mime.contains("text/plain") {
                statusMessage = "Server did not return audio for \(track.title)."
                return
            }

            let size = (try? tmpURL.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard size > 2048 else {
                statusMessage = "Audio file was empty for \(track.title)."
                return
            }

            let ext: String
            if mime.contains("mp4") || mime.contains("m4a") || mime.contains("aac") || resolvedURL.pathExtension.lowercased() == "m4a" {
                ext = "m4a"
            } else if mime.contains("ogg") || mime.contains("opus") {
                ext = "ogg"
            } else {
                ext = "mp3"
            }

            let safeId = track.id.replacingOccurrences(of: "[^a-zA-Z0-9._-]", with: "_", options: .regularExpression)
            let fileName = "\(safeId).\(ext)"
            let destURL = vaultDir.appendingPathComponent(fileName)
            if fileManager.fileExists(atPath: destURL.path) {
                try? fileManager.removeItem(at: destURL)
            }
            try fileManager.moveItem(at: tmpURL, to: destURL)

            fileMap[track.id] = fileName
            offlineTracks.removeAll { $0.id == track.id }
            offlineTracks.insert(track, at: 0)
            persist()
            statusMessage = "Saved \(track.title) to Offline Vault."
        } catch {
            statusMessage = "Download error: \(error.localizedDescription)"
        }
    }

    func deleteOffline(_ track: Track) {
        if let url = localFileURL(for: track) {
            try? fileManager.removeItem(at: url)
        }
        fileMap.removeValue(forKey: track.id)
        offlineTracks.removeAll { $0.id == track.id }
        persist()
    }

    func formattedVaultSize() -> String {
        let files = (try? fileManager.contentsOfDirectory(at: vaultDir, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        let total = files.reduce(Int64(0)) { sum, url in
            sum + Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        return ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
    }

    private func loadSavedState() {
        if let d = try? Data(contentsOf: offlineMetaURL),
           let decoded = try? JSONDecoder().decode([Track].self, from: d) {
            offlineTracks = decoded
        }
        if let d = try? Data(contentsOf: likedMetaURL),
           let decoded = try? JSONDecoder().decode([Track].self, from: d) {
            likedTracks = decoded
        }
        if let d = try? Data(contentsOf: fileMapURL),
           let decoded = try? JSONDecoder().decode([String: String].self, from: d) {
            fileMap = decoded
        }
    }

    private func persist() {
        if let d = try? JSONEncoder().encode(offlineTracks) { try? d.write(to: offlineMetaURL) }
        if let d = try? JSONEncoder().encode(likedTracks) { try? d.write(to: likedMetaURL) }
        if let d = try? JSONEncoder().encode(fileMap) { try? d.write(to: fileMapURL) }
    }
}
