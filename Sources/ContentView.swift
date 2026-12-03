import SwiftUI

extension Color {
    static let beatBg = Color(red: 0.04, green: 0.03, blue: 0.07)
    static let beatCard = Color(red: 0.11, green: 0.07, blue: 0.20)
    static let beatPurple = Color(red: 0.66, green: 0.33, blue: 0.97)
    static let beatLavender = Color(red: 0.91, green: 0.84, blue: 1.00)
}

struct ContentView: View {
    @EnvironmentObject var player: AudioPlayerManager
    @EnvironmentObject var vault: OfflineVault

    @State private var trending: [Track] = []
    @State private var radioStations: [Track] = []
    @State private var isLoadingHome = true

    @State private var query = ""
    @State private var searchResults = SearchResults(fullTracks: [], previews: [], radioStations: [])
    @State private var isSearching = false
    @State private var showNowPlaying = false

    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                homeTab
                    .tabItem { Label("Home", systemImage: "house.fill") }

                searchTab
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }

                libraryTab
                    .tabItem { Label("Library", systemImage: "music.note.list") }
            }
            .tint(.beatPurple)

            if let current = player.currentTrack {
                MiniPlayerBar(track: current)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 54)
                    .onTapGesture { showNowPlaying = true }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingSheet()
                .environmentObject(player)
                .environmentObject(vault)
        }
        .task {
            player.attachVault(vault)
            if trending.isEmpty {
                isLoadingHome = true
                async let t = MusicAPI.shared.fetchTrending()
                async let r = MusicAPI.shared.fetchTopRadio(limit: 10)
                trending = await t
                radioStations = await r
                isLoadingHome = false
            }
        }
    }

    private var homeTab: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let err = player.errorMessage ?? vault.statusMessage {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(Color.beatLavender)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 10))
                    }

                    if isLoadingHome {
                        ProgressView("Loading BEAT-XR catalog...")
                            .frame(maxWidth: .infinity, minHeight: 160)
                    } else {
                        SectionHeader(title: "Trending Full Tracks")
                        ForEach(Array(trending.enumerated()), id: \.element.id) { idx, track in
                            TrackRow(track: track) {
                                player.play(queue: trending, startIndex: idx)
                            }
                        }

                        if !radioStations.isEmpty {
                            SectionHeader(title: "Live Global Radio")
                            ForEach(Array(radioStations.enumerated()), id: \.element.id) { idx, station in
                                TrackRow(track: station) {
                                    player.play(queue: radioStations, startIndex: idx)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 96)
            }
            .background(Color.beatBg)
            .navigationTitle("BEAT-XR")
        }
    }

    private var searchTab: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Search songs, artists, radio...", text: $query)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.search)
                        .onSubmit { runSearch() }
                    if !query.isEmpty {
                        Button {
                            query = ""
                            searchResults = SearchResults(fullTracks: [], previews: [], radioStations: [])
                        } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                        }
                    }
                    Button("Go") { runSearch() }
                        .buttonStyle(.borderedProminent)
                        .tint(.beatPurple)
                }
                .padding(10)
                .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal, 14)

                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        if isSearching {
                            ProgressView("Searching Audius, Deezer, iTunes & Radio...")
                                .frame(maxWidth: .infinity, minHeight: 140)
                        } else if searchResults.fullTracks.isEmpty && searchResults.previews.isEmpty && searchResults.radioStations.isEmpty {
                            Text("Search any artist, song, or genre above.")
                                .foregroundStyle(.secondary)
                                .frame(maxWidth: .infinity, minHeight: 140)
                        } else {
                            if !searchResults.fullTracks.isEmpty {
                                SectionHeader(title: "Full Playable & Downloadable")
                                ForEach(Array(searchResults.fullTracks.enumerated()), id: \.element.id) { idx, track in
                                    TrackRow(track: track) {
                                        player.play(queue: searchResults.fullTracks, startIndex: idx)
                                    }
                                }
                            }
                            if !searchResults.previews.isEmpty {
                                SectionHeader(title: "Official 30s Previews (Deezer & iTunes)")
                                ForEach(Array(searchResults.previews.enumerated()), id: \.element.id) { idx, track in
                                    TrackRow(track: track) {
                                        player.play(queue: searchResults.previews, startIndex: idx)
                                    }
                                }
                            }
                            if !searchResults.radioStations.isEmpty {
                                SectionHeader(title: "Live Radio")
                                ForEach(Array(searchResults.radioStations.enumerated()), id: \.element.id) { idx, station in
                                    TrackRow(track: station) {
                                        player.play(queue: searchResults.radioStations, startIndex: idx)
                                    }
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 96)
                }
            }
            .background(Color.beatBg)
            .navigationTitle("Search")
        }
    }

    private var libraryTab: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Offline Vault").font(.headline)
                            Text("\(vault.offlineTracks.count) songs • \(vault.formattedVaultSize())")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.title2).foregroundStyle(Color.beatPurple)
                    }
                    .padding(14)
                    .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 14))

                    if !vault.offlineTracks.isEmpty {
                        SectionHeader(title: "Downloaded Songs")
                        ForEach(Array(vault.offlineTracks.enumerated()), id: \.element.id) { idx, track in
                            TrackRow(track: track, allowDeleteOffline: true) {
                                player.play(queue: vault.offlineTracks, startIndex: idx)
                            }
                        }
                    }

                    SectionHeader(title: "Liked Songs (\(vault.likedTracks.count))")
                    if vault.likedTracks.isEmpty {
                        Text("Tap the heart icon on any track to save it here.")
                            .font(.subheadline).foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(vault.likedTracks.enumerated()), id: \.element.id) { idx, track in
                            TrackRow(track: track) {
                                player.play(queue: vault.likedTracks, startIndex: idx)
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 96)
            }
            .background(Color.beatBg)
            .navigationTitle("Library")
        }
    }

    private func runSearch() {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        isSearching = true
        Task {
            searchResults = await MusicAPI.shared.searchAll(query: trimmed)
            isSearching = false
        }
    }
}

struct SectionHeader: View {
    let title: String
    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(Color.beatLavender)
            .padding(.top, 4)
    }
}

struct TrackRow: View {
    @EnvironmentObject var player: AudioPlayerManager
    @EnvironmentObject var vault: OfflineVault
    let track: Track
    var allowDeleteOffline: Bool = false
    let onTap: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(urlString: track.artworkURL, size: 50)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(player.currentTrack?.id == track.id ? Color.beatPurple : .white)
                    .lineLimit(1)
                Text(track.artist)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(vault.isDownloaded(track) ? "OFFLINE" : track.badgeText)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(vault.isDownloaded(track) ? .green : Color.beatLavender)
            }

            Spacer()

            Button { vault.toggleLike(track) } label: {
                Image(systemName: vault.isLiked(track) ? "heart.fill" : "heart")
                    .foregroundStyle(vault.isLiked(track) ? .pink : .secondary)
            }
            .buttonStyle(.plain)

            if allowDeleteOffline {
                Button { vault.deleteOffline(track) } label: {
                    Image(systemName: "trash").foregroundStyle(.red)
                }
                .buttonStyle(.plain)
            } else if track.isDownloadable {
                if vault.downloadingIds.contains(track.id) {
                    ProgressView().scaleEffect(0.8)
                } else if vault.isDownloaded(track) {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Button {
                        Task { await vault.download(track) }
                    } label: {
                        Image(systemName: "arrow.down.circle").foregroundStyle(Color.beatLavender)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(10)
        .background(Color.beatCard.opacity(0.78), in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
    }
}

struct ArtworkThumb: View {
    let urlString: String?
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10).fill(Color.beatPurple.opacity(0.25))
            Image(systemName: "music.note").foregroundStyle(Color.beatLavender)
            if let str = urlString, let url = URL(string: str) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Color.clear
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

struct MiniPlayerBar: View {
    @EnvironmentObject var player: AudioPlayerManager
    let track: Track

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(urlString: track.artworkURL, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).font(.subheadline.weight(.bold)).lineLimit(1)
                Text(player.isBuffering ? "Loading stream..." : track.artist)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Button { player.togglePlayPause() } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.title3).foregroundStyle(Color.beatLavender)
            }
            Button { player.skipNext() } label: {
                Image(systemName: "forward.fill")
                    .font(.title3).foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.beatPurple.opacity(0.5), lineWidth: 1))
    }
}

struct NowPlayingSheet: View {
    @EnvironmentObject var player: AudioPlayerManager
    @EnvironmentObject var vault: OfflineVault
    @Environment(\.dismiss) var dismiss

    var body: some View {
        VStack(spacing: 22) {
            Capsule().fill(Color.secondary.opacity(0.5)).frame(width: 42, height: 5).padding(.top, 10)

            if let track = player.currentTrack {
                ArtworkThumb(urlString: track.artworkURL, size: 260)
                    .shadow(color: Color.beatPurple.opacity(0.45), radius: 22)

                VStack(spacing: 6) {
                    Text(track.title).font(.title2.bold()).multilineTextAlignment(.center).lineLimit(2)
                    Text(track.artist).font(.subheadline).foregroundStyle(.secondary)
                    Text(vault.isDownloaded(track) ? "OFFLINE VAULT" : track.badgeText)
                        .font(.caption2.bold()).foregroundStyle(Color.beatLavender)
                }
                .padding(.horizontal)

                if track.source != .radio {
                    VStack(spacing: 4) {
                        Slider(
                            value: Binding(
                                get: { min(player.currentTime, max(player.duration, 1)) },
                                set: { player.seek(to: $0) }
                            ),
                            in: 0...max(player.duration, 1)
                        )
                        .tint(.beatPurple)

                        HStack {
                            Text(formatSec(player.currentTime))
                            Spacer()
                            Text(formatSec(player.duration))
                        }
                        .font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 24)
                }

                HStack(spacing: 30) {
                    Button { player.shuffleEnabled.toggle() } label: {
                        Image(systemName: "shuffle")
                            .foregroundStyle(player.shuffleEnabled ? Color.beatPurple : .secondary)
                    }
                    Button { player.skipPrevious() } label: {
                        Image(systemName: "backward.fill").font(.title)
                    }
                    Button { player.togglePlayPause() } label: {
                        Image(systemName: player.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 62))
                            .foregroundStyle(Color.beatPurple)
                    }
                    Button { player.skipNext() } label: {
                        Image(systemName: "forward.fill").font(.title)
                    }
                    Button { player.repeatOne.toggle() } label: {
                        Image(systemName: "repeat.1")
                            .foregroundStyle(player.repeatOne ? Color.beatPurple : .secondary)
                    }
                }
                .foregroundStyle(.white)

                HStack(spacing: 28) {
                    Button { vault.toggleLike(track) } label: {
                        Label(vault.isLiked(track) ? "Liked" : "Like",
                              systemImage: vault.isLiked(track) ? "heart.fill" : "heart")
                    }
                    if track.isDownloadable {
                        Button {
                            Task { await vault.download(track) }
                        } label: {
                            Label(vault.isDownloaded(track) ? "Saved Offline" : "Save Offline",
                                  systemImage: vault.isDownloaded(track) ? "checkmark.circle.fill" : "arrow.down.circle")
                        }
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.beatLavender)
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.beatBg)
    }

    private func formatSec(_ sec: Double) -> String {
        let total = max(0, Int(sec))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
