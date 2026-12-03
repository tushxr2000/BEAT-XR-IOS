import Foundation

actor MusicAPI {
    static let shared = MusicAPI()

    private let appName = "BEATXR"
    private let fallbackAudiusHosts = [
        "https://discoveryprovider.audius.co",
        "https://discoveryprovider2.audius.co",
        "https://discoveryprovider3.audius.co"
    ]
    private let radioMirrors = [
        "https://de1.api.radio-browser.info",
        "https://nl1.api.radio-browser.info",
        "https://at1.api.radio-browser.info"
    ]

    private var cachedAudiusHosts: [String] = []
    private var hostsFetchedAt: Date = .distantPast
    private var preferredAudiusHost: String?

    func discoverAudiusHosts() async -> [String] {
        if !cachedAudiusHosts.isEmpty && Date().timeIntervalSince(hostsFetchedAt) < 900 {
            return prioritized(cachedAudiusHosts)
        }

        var fetched: [String] = []
        if let url = URL(string: "https://api.audius.co"),
           let data = await fetchData(url: url, timeout: 6),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let arr = root["data"] as? [String] {
            fetched = arr
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/")) }
                .filter { $0.hasPrefix("https://") }
                .shuffled()
        }

        var seen = Set<String>()
        let combined = (fetched + fallbackAudiusHosts).filter { seen.insert($0).inserted }
        cachedAudiusHosts = combined
        hostsFetchedAt = Date()
        return prioritized(combined)
    }

    private func prioritized(_ hosts: [String]) -> [String] {
        guard let pref = preferredAudiusHost, hosts.contains(pref) else { return hosts }
        return [pref] + hosts.filter { $0 != pref }
    }

    func resolvePlayableURL(for track: Track) async -> URL? {
        switch track.source {
        case .audius:
            let hosts = await discoverAudiusHosts()
            for host in hosts.prefix(4) {
                guard let candidate = URL(string: "\(host)/v1/tracks/\(track.providerTrackId)/stream?app_name=\(appName)") else {
                    continue
                }
                if let verified = await probeStreamURL(candidate) {
                    preferredAudiusHost = host
                    return verified
                }
            }
            let backup = hosts.first ?? fallbackAudiusHosts[0]
            return URL(string: "\(backup)/v1/tracks/\(track.providerTrackId)/stream?app_name=\(appName)")

        case .deezer:
            if let apiURL = URL(string: "https://api.deezer.com/track/\(track.providerTrackId)"),
               let data = await fetchData(url: apiURL, timeout: 6),
               let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let preview = root["preview"] as? String,
               preview.hasPrefix("http"),
               let fresh = URL(string: preview),
               let verified = await probeStreamURL(fresh) {
                return verified
            }
            if let stored = URL(string: track.streamURL),
               let verifiedStored = await probeStreamURL(stored) {
                return verifiedStored
            }
            let itunesBackup = await searchITunes(query: "\(track.title) \(track.artist)", limit: 1)
            if let fallbackStr = itunesBackup.first?.streamURL,
               let fallbackURL = URL(string: fallbackStr) {
                return fallbackURL
            }
            return URL(string: track.streamURL)

        case .itunes, .archive, .radio:
            return URL(string: track.streamURL)
        }
    }

    private func probeStreamURL(_ url: URL) async -> URL? {
        var req = URLRequest(url: url)
        req.httpMethod = "GET"
        req.timeoutInterval = 7
        req.setValue("BEAT-XR-iOS/1.1", forHTTPHeaderField: "User-Agent")
        req.setValue("bytes=0-1", forHTTPHeaderField: "Range")

        do {
            let (_, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse,
                  http.statusCode == 200 || http.statusCode == 206 else {
                return nil
            }
            let mime = (http.mimeType ?? "").lowercased()
            if mime.contains("html") || mime.contains("json") || mime.contains("xml") {
                return nil
            }
            return http.url ?? url
        } catch {
            return nil
        }
    }

    func fetchTrending() async -> [Track] {
        let hosts = await discoverAudiusHosts()
        for host in hosts.prefix(3) {
            guard let url = URL(string: "\(host)/v1/tracks/trending?time=week&limit=20&app_name=\(appName)"),
                  let data = await fetchData(url: url, timeout: 8) else {
                continue
            }
            let parsed = parseAudiusTracks(data: data, host: host)
            if !parsed.isEmpty {
                preferredAudiusHost = host
                return parsed
            }
        }
        return await searchArchive(query: "chill lofi instrumental", limit: 10)
    }

    func fetchTopRadio(limit: Int = 12) async -> [Track] {
        await searchRadio(query: nil, limit: limit)
    }

    func searchAll(query: String) async -> SearchResults {
        let clean = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else {
            return SearchResults(fullTracks: [], previews: [], radioStations: [])
        }

        async let audiusTask = searchAudius(query: clean, limit: 20)
        async let itunesTask = searchITunes(query: clean, limit: 15)
        async let deezerTask = searchDeezer(query: clean, limit: 18)
        async let radioTask = searchRadio(query: clean, limit: 8)

        var full = await audiusTask
        if full.count < 4 {
            let archive = await searchArchive(query: clean, limit: 8)
            full.append(contentsOf: archive)
        }
        let previews = dedupe((await itunesTask) + (await deezerTask))
        let radio = await radioTask

        return SearchResults(
            fullTracks: dedupe(full),
            previews: previews,
            radioStations: radio
        )
    }

    private func searchAudius(query: String, limit: Int) async -> [Track] {
        let hosts = await discoverAudiusHosts()
        for host in hosts.prefix(3) {
            var comps = URLComponents(string: "\(host)/v1/tracks/search")
            comps?.queryItems = [
                URLQueryItem(name: "query", value: query),
                URLQueryItem(name: "limit", value: "\(limit)"),
                URLQueryItem(name: "app_name", value: appName)
            ]
            guard let url = comps?.url,
                  let data = await fetchData(url: url, timeout: 7) else { continue }
            let tracks = parseAudiusTracks(data: data, host: host)
            if !tracks.isEmpty {
                preferredAudiusHost = host
                return tracks
            }
        }
        return []
    }

    private func parseAudiusTracks(data: Data, host: String) -> [Track] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = root["data"] as? [[String: Any]] else { return [] }

        return arr.compactMap { obj in
            if (obj["is_stream_gated"] as? Bool) == true { return nil }
            guard let id = obj["id"] as? String, !id.isEmpty,
                  let title = obj["title"] as? String, !title.isEmpty else { return nil }
            let user = obj["user"] as? [String: Any]
            let artist = (user?["name"] as? String)?.isEmpty == false ? (user?["name"] as! String) : "Audius Artist"
            let genre = (obj["genre"] as? String)?.isEmpty == false ? (obj["genre"] as! String) : "Audius"
            let dur = (obj["duration"] as? Double) ?? Double(obj["duration"] as? Int ?? 180)
            let art = obj["artwork"] as? [String: Any]
            let artwork = (art?["480x480"] as? String) ?? (art?["150x150"] as? String)

            return Track(
                id: "aud_\(id)",
                providerTrackId: id,
                title: title,
                artist: artist,
                album: genre,
                durationSec: max(dur, 1),
                streamURL: "\(host)/v1/tracks/\(id)/stream?app_name=\(appName)",
                artworkURL: artwork,
                source: .audius
            )
        }
    }

    private func searchDeezer(query: String, limit: Int) async -> [Track] {
        var comps = URLComponents(string: "https://api.deezer.com/search")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        guard let url = comps?.url,
              let data = await fetchData(url: url, timeout: 7),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = root["data"] as? [[String: Any]] else { return [] }

        return arr.compactMap { item in
            guard let idNum = item["id"] as? NSNumber,
                  let title = item["title"] as? String, !title.isEmpty,
                  let preview = item["preview"] as? String, preview.hasPrefix("http") else { return nil }
            let artist = (item["artist"] as? [String: Any])?["name"] as? String ?? "Unknown Artist"
            let albumObj = item["album"] as? [String: Any]
            let album = albumObj?["title"] as? String ?? "Deezer"
            let cover = (albumObj?["cover_big"] as? String) ?? (albumObj?["cover_medium"] as? String)
            let idStr = idNum.stringValue

            return Track(
                id: "dz_\(idStr)",
                providerTrackId: idStr,
                title: title,
                artist: artist,
                album: album,
                durationSec: 30,
                streamURL: preview,
                artworkURL: cover,
                source: .deezer
            )
        }
    }

    private func searchITunes(query: String, limit: Int) async -> [Track] {
        var comps = URLComponents(string: "https://itunes.apple.com/search")
        comps?.queryItems = [
            URLQueryItem(name: "term", value: query),
            URLQueryItem(name: "media", value: "music"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "\(limit)")
        ]
        guard let url = comps?.url,
              let data = await fetchData(url: url, timeout: 7),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = root["results"] as? [[String: Any]] else { return [] }

        return arr.compactMap { item in
            guard let idNum = item["trackId"] as? NSNumber,
                  let title = item["trackName"] as? String, !title.isEmpty,
                  let preview = item["previewUrl"] as? String, preview.hasPrefix("http") else { return nil }
            let artist = item["artistName"] as? String ?? "Unknown Artist"
            let album = item["collectionName"] as? String ?? "iTunes"
            let art = (item["artworkUrl100"] as? String)?.replacingOccurrences(of: "100x100bb", with: "600x600bb")
            let idStr = idNum.stringValue

            return Track(
                id: "it_\(idStr)",
                providerTrackId: idStr,
                title: title,
                artist: artist,
                album: album,
                durationSec: 30,
                streamURL: preview,
                artworkURL: art,
                source: .itunes
            )
        }
    }

    private func searchRadio(query: String?, limit: Int) async -> [Track] {
        for mirror in radioMirrors {
            var comps = URLComponents(string: "\(mirror)/json/stations/search")
            var items = [
                URLQueryItem(name: "order", value: "clickcount"),
                URLQueryItem(name: "reverse", value: "true"),
                URLQueryItem(name: "hidebroken", value: "true"),
                URLQueryItem(name: "limit", value: "\(limit)")
            ]
            if let q = query, !q.isEmpty {
                items.append(URLQueryItem(name: "name", value: q))
            }
            comps?.queryItems = items
            guard let url = comps?.url,
                  let data = await fetchData(url: url, timeout: 6),
                  let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { continue }

            let stations: [Track] = arr.compactMap { obj in
                guard let uuid = obj["stationuuid"] as? String, !uuid.isEmpty,
                      let name = obj["name"] as? String, !name.trimmingCharacters(in: .whitespaces).isEmpty,
                      let stream = obj["url_resolved"] as? String, stream.hasPrefix("http") else { return nil }
                let country = (obj["country"] as? String) ?? ""
                let favicon = (obj["favicon"] as? String).flatMap { $0.hasPrefix("http") ? $0 : nil }
                return Track(
                    id: "rad_\(uuid)",
                    providerTrackId: uuid,
                    title: name.trimmingCharacters(in: .whitespacesAndNewlines),
                    artist: country.isEmpty ? "Live Radio" : country,
                    album: "Live Radio",
                    durationSec: 0,
                    streamURL: stream,
                    artworkURL: favicon,
                    source: .radio
                )
            }
            if !stations.isEmpty { return stations }
        }
        return []
    }

    private func searchArchive(query: String, limit: Int) async -> [Track] {
        var comps = URLComponents(string: "https://archive.org/advancedsearch.php")
        comps?.queryItems = [
            URLQueryItem(name: "q", value: "(\(query)) AND mediatype:(audio)"),
            URLQueryItem(name: "fl[]", value: "identifier"),
            URLQueryItem(name: "fl[]", value: "title"),
            URLQueryItem(name: "fl[]", value: "creator"),
            URLQueryItem(name: "rows", value: "\(limit)"),
            URLQueryItem(name: "page", value: "1"),
            URLQueryItem(name: "output", value: "json")
        ]
        guard let url = comps?.url,
              let data = await fetchData(url: url, timeout: 8),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let resp = root["response"] as? [String: Any],
              let docs = resp["docs"] as? [[String: Any]] else { return [] }

        var results: [Track] = []
        for doc in docs.prefix(5) {
            guard let id = doc["identifier"] as? String, !id.isEmpty,
                  let metaURL = URL(string: "https://archive.org/metadata/\(id)"),
                  let metaData = await fetchData(url: metaURL, timeout: 7),
                  let metaRoot = try? JSONSerialization.jsonObject(with: metaData) as? [String: Any],
                  let files = metaRoot["files"] as? [[String: Any]] else { continue }

            let chosen = files.first { f in
                let name = (f["name"] as? String)?.lowercased() ?? ""
                return name.hasSuffix(".mp3")
            }
            guard let fileName = chosen?["name"] as? String,
                  let encoded = fileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else { continue }

            let title = (chosen?["title"] as? String) ?? firstString(doc["title"]) ?? id
            let creator = (chosen?["creator"] as? String) ?? firstString(doc["creator"]) ?? "Open Artist"
            results.append(
                Track(
                    id: "ia_\(id)",
                    providerTrackId: id,
                    title: title,
                    artist: creator,
                    album: "Internet Archive",
                    durationSec: 180,
                    streamURL: "https://archive.org/download/\(id)/\(encoded)",
                    artworkURL: "https://archive.org/services/img/\(id)",
                    source: .archive
                )
            )
        }
        return results
    }

    private func firstString(_ value: Any?) -> String? {
        if let s = value as? String, !s.isEmpty { return s }
        if let arr = value as? [String], let first = arr.first, !first.isEmpty { return first }
        return nil
    }

    private func dedupe(_ tracks: [Track]) -> [Track] {
        var seen = Set<String>()
        return tracks.filter { t in
            let key = "\(t.title.lowercased())|\(t.artist.lowercased())"
            return seen.insert(key).inserted
        }
    }

    private func fetchData(url: URL, timeout: TimeInterval) async -> Data? {
        var req = URLRequest(url: url)
        req.timeoutInterval = timeout
        req.setValue("BEAT-XR-iOS/1.1", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse,
              (200...299).contains(http.statusCode) else { return nil }
        return data
    }
}
