import Combine
import Foundation
import AVFoundation
import MediaPlayer

@MainActor
final class AudioPlayerManager: ObservableObject {
    @Published var currentTrack: Track?
    @Published var isPlaying: Bool = false
    @Published var isBuffering: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var shuffleEnabled: Bool = false
    @Published var repeatOne: Bool = false
    @Published var errorMessage: String?

    private var queue: [Track] = []
    private var currentIndex: Int = 0
    private var player: AVPlayer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var loadTask: Task<Void, Never>?
    private weak var vault: OfflineVault?

    init() {
        configureAudioSession()
        configureRemoteCommands()
    }

    func attachVault(_ vault: OfflineVault) {
        self.vault = vault
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
    }

    private func configureRemoteCommands() {
        let cmd = MPRemoteCommandCenter.shared()
        cmd.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        cmd.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        cmd.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.togglePlayPause() }
            return .success
        }
        cmd.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipNext() }
            return .success
        }
        cmd.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipPrevious() }
            return .success
        }
        cmd.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let pos = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            Task { @MainActor in self?.seek(to: pos.positionTime) }
            return .success
        }
    }

    func play(queue: [Track], startIndex: Int) {
        guard !queue.isEmpty, queue.indices.contains(startIndex) else { return }
        self.queue = queue
        self.currentIndex = startIndex
        loadAndPlay(track: queue[startIndex])
    }

    private func loadAndPlay(track: Track) {
        loadTask?.cancel()
        clearObservers()
        errorMessage = nil
        currentTrack = track
        currentTime = 0
        duration = track.durationSec
        isBuffering = true
        isPlaying = false

        loadTask = Task { [weak self] in
            guard let self = self else { return }
            let playbackURL: URL?
            if let localURL = self.vault?.localFileURL(for: track) {
                playbackURL = localURL
            } else {
                playbackURL = await MusicAPI.shared.resolvePlayableURL(for: track)
            }

            guard !Task.isCancelled else { return }
            guard let finalURL = playbackURL else {
                self.isBuffering = false
                self.errorMessage = "Could not load stream for \(track.title)."
                return
            }

            let asset = AVURLAsset(
                url: finalURL,
                options: [AVURLAssetHTTPUserAgentKey: "BEAT-XR-iOS/1.1"]
            )
            let item = AVPlayerItem(asset: asset)
            if self.player == nil {
                self.player = AVPlayer(playerItem: item)
            } else {
                self.player?.replaceCurrentItem(with: item)
            }

            self.installObservers(for: item)
            self.player?.play()
            self.updateNowPlaying()
        }
    }

    private func installObservers(for item: AVPlayerItem) {
        guard let player = player else { return }
        let interval = CMTime(seconds: 0.4, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            Task { @MainActor in
                guard let self = self, let p = self.player else { return }
                let secs = time.seconds
                if secs.isFinite && secs >= 0 {
                    self.currentTime = secs
                }
                if let dur = p.currentItem?.duration.seconds, dur.isFinite && dur > 0 {
                    self.duration = dur
                }
                if p.currentItem?.status == .failed {
                    self.isBuffering = false
                    self.isPlaying = false
                    self.errorMessage = p.currentItem?.error?.localizedDescription ?? "Playback failed."
                } else {
                    self.isBuffering = (p.timeControlStatus == .waitingToPlayAtSpecifiedRate)
                    self.isPlaying = (p.timeControlStatus == .playing)
                }
                self.updateNowPlaying()
            }
        }

        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleTrackEnded()
            }
        }
    }

    private func clearObservers() {
        if let obs = timeObserver, let p = player {
            p.removeTimeObserver(obs)
        }
        timeObserver = nil
        if let endObs = endObserver {
            NotificationCenter.default.removeObserver(endObs)
        }
        endObserver = nil
    }

    private func handleTrackEnded() {
        if repeatOne {
            seek(to: 0)
            player?.play()
            isPlaying = true
        } else {
            skipNext()
        }
    }

    func togglePlayPause() {
        if isPlaying { pause() } else { resume() }
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlaying()
    }

    func resume() {
        player?.play()
        isPlaying = true
        updateNowPlaying()
    }

    func seek(to seconds: Double) {
        let clamped = max(0, seconds)
        let target = CMTime(seconds: clamped, preferredTimescale: 600)
        player?.seek(to: target)
        currentTime = clamped
        updateNowPlaying()
    }

    func skipNext() {
        guard !queue.isEmpty else { return }
        if shuffleEnabled && queue.count > 1 {
            var next = Int.random(in: 0..<queue.count)
            if next == currentIndex { next = (currentIndex + 1) % queue.count }
            currentIndex = next
        } else {
            currentIndex = (currentIndex + 1) % queue.count
        }
        loadAndPlay(track: queue[currentIndex])
    }

    func skipPrevious() {
        guard !queue.isEmpty else { return }
        if currentTime > 4 {
            seek(to: 0)
            return
        }
        currentIndex = (currentIndex - 1 + queue.count) % queue.count
        loadAndPlay(track: queue[currentIndex])
    }

    private func updateNowPlaying() {
        guard let track = currentTrack else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: track.artist,
            MPMediaItemPropertyAlbumTitle: track.album,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
