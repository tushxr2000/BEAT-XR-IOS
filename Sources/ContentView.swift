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
    @EnvironmentObject var lang: LanguageManager

    @State private var showIntro = true
    @State private var introReplayID = UUID()

    @State private var trending: [Track] = []
    @State private var radioStations: [Track] = []
    @State private var isLoadingHome = true

    @State private var query = ""
    @State private var searchResults = SearchResults(fullTracks: [], previews: [], radioStations: [])
    @State private var isSearching = false
    @State private var showNowPlaying = false

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                FluidPurpleTopHeader {
                    introReplayID = UUID()
                    showIntro = true
                }

                TopAdBannerView()

                ZStack(alignment: .bottom) {
                    TabView {
                        homeTab
                            .tabItem { Label(lang.t("home"), systemImage: "house.fill") }

                        searchTab
                            .tabItem { Label(lang.t("search"), systemImage: "magnifyingglass") }

                        libraryTab
                            .tabItem { Label(lang.t("library"), systemImage: "music.note.list") }
                    }
                    .tint(.beatPurple)

                    if let current = player.currentTrack {
                        MiniPlayerBar(track: current)
                            .padding(.horizontal, 10)
                            .padding(.bottom, 54)
                            .onTapGesture { showNowPlaying = true }
                    }
                }
            }

            if showIntro {
                BeatXrSnakeIntroSlideshow {
                    withAnimation(.easeOut(duration: 0.25)) {
                        showIntro = false
                    }
                }
                .id(introReplayID)
                .zIndex(10)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingSheet()
                .environmentObject(player)
                .environmentObject(vault)
                .environmentObject(lang)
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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let err = player.errorMessage ?? vault.statusMessage {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(Color.beatLavender)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 10))
                }

                if isLoadingHome {
                    ProgressView(lang.t("loading"))
                        .frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    SectionHeader(title: lang.t("trending"))
                    ForEach(Array(trending.enumerated()), id: \.element.id) { idx, track in
                        TrackRow(track: track) {
                            player.play(queue: trending, startIndex: idx)
                        }
                    }

                    if !radioStations.isEmpty {
                        SectionHeader(title: lang.t("live_radio"))
                        ForEach(Array(radioStations.enumerated()), id: \.element.id) { idx, station in
                            TrackRow(track: station) {
                                player.play(queue: radioStations, startIndex: idx)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .background(Color.beatBg)
    }

    private var searchTab: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField(lang.t("search_hint"), text: $query)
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
                Button(lang.t("go")) { runSearch() }
                    .buttonStyle(.borderedProminent)
                    .tint(.beatPurple)
            }
            .padding(10)
            .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 14)
            .padding(.top, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let err = player.errorMessage ?? vault.statusMessage {
                        Text(err)
                            .font(.caption)
                            .foregroundStyle(Color.beatLavender)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 10))
                    }

                    if isSearching {
                        ProgressView(lang.t("searching"))
                            .frame(maxWidth: .infinity, minHeight: 140)
                    } else if searchResults.fullTracks.isEmpty && searchResults.previews.isEmpty && searchResults.radioStations.isEmpty {
                        Text(lang.t("search_empty"))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 140)
                    } else {
                        if !searchResults.fullTracks.isEmpty {
                            SectionHeader(title: lang.t("full_tracks"))
                            ForEach(Array(searchResults.fullTracks.enumerated()), id: \.element.id) { idx, track in
                                TrackRow(track: track) {
                                    player.play(queue: searchResults.fullTracks, startIndex: idx)
                                }
                            }
                        }
                        if !searchResults.previews.isEmpty {
                            SectionHeader(title: lang.t("previews"))
                            ForEach(Array(searchResults.previews.enumerated()), id: \.element.id) { idx, track in
                                TrackRow(track: track) {
                                    player.play(queue: searchResults.previews, startIndex: idx)
                                }
                            }
                        }
                        if !searchResults.radioStations.isEmpty {
                            SectionHeader(title: lang.t("live_radio"))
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
    }

    private var libraryTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lang.t("offline_vault")).font(.headline)
                        Text("\(vault.offlineTracks.count) \(lang.t("songs")) • \(vault.formattedVaultSize())")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "arrow.down.circle.fill")
                        .font(.title2).foregroundStyle(Color.beatPurple)
                }
                .padding(14)
                .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 14))

                HStack {
                    Label(lang.t("language"), systemImage: "globe")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Picker(lang.t("language"), selection: $lang.current) {
                        ForEach(AppLanguage.allCases) { item in
                            Text(item.displayName).tag(item)
                        }
                    }
                    .tint(Color.beatLavender)
                }
                .padding(12)
                .background(Color.beatCard, in: RoundedRectangle(cornerRadius: 14))

                if !vault.offlineTracks.isEmpty {
                    SectionHeader(title: lang.t("downloaded"))
                    ForEach(Array(vault.offlineTracks.enumerated()), id: \.element.id) { idx, track in
                        TrackRow(track: track, allowDeleteOffline: true) {
                            player.play(queue: vault.offlineTracks, startIndex: idx)
                        }
                    }
                }

                SectionHeader(title: "\(lang.t("liked")) (\(vault.likedTracks.count))")
                if vault.likedTracks.isEmpty {
                    Text(lang.t("liked_empty"))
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
            .padding(.top, 6)
            .padding(.bottom, 96)
        }
        .background(Color.beatBg)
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
    @EnvironmentObject var lang: LanguageManager
    let track: Track

    var body: some View {
        HStack(spacing: 12) {
            ArtworkThumb(urlString: track.artworkURL, size: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(track.title).font(.subheadline.weight(.bold)).lineLimit(1)
                Text(player.isBuffering ? lang.t("loading_stream") : track.artist)
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            if player.isBuffering {
                ProgressView()
                    .tint(Color.beatLavender)
            } else {
                Button { player.togglePlayPause() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.title3).foregroundStyle(Color.beatLavender)
                }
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
    @EnvironmentObject var lang: LanguageManager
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
                        Label(vault.isLiked(track) ? lang.t("liked_btn") : lang.t("like"),
                              systemImage: vault.isLiked(track) ? "heart.fill" : "heart")
                    }
                    if track.isDownloadable {
                        Button {
                            Task { await vault.download(track) }
                        } label: {
                            Label(vault.isDownloaded(track) ? lang.t("saved_offline") : lang.t("save_offline"),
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
