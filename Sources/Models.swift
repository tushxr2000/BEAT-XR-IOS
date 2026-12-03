import Foundation

enum TrackSource: String, Codable, Hashable {
    case audius
    case deezer
    case itunes
    case archive
    case radio
}

struct Track: Identifiable, Codable, Hashable {
    let id: String
    let providerTrackId: String
    let title: String
    let artist: String
    let album: String
    let durationSec: Double
    let streamURL: String
    let artworkURL: String?
    let source: TrackSource

    var isDownloadable: Bool {
        source == .audius || source == .archive
    }

    var isPreview: Bool {
        source == .deezer || source == .itunes
    }

    var badgeText: String {
        switch source {
        case .audius: return "FULL • AUDIUS"
        case .archive: return "FULL • ARCHIVE"
        case .deezer: return "PREVIEW • 30S"
        case .itunes: return "PREVIEW • 30S"
        case .radio: return "LIVE RADIO"
        }
    }
}

struct SearchResults {
    let fullTracks: [Track]
    let previews: [Track]
    let radioStations: [Track]
}
