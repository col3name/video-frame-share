import AVFoundation
import Combine
import UIKit

struct PlayerToast: Identifiable {
    enum Kind { case photo, confirmation }

    let id = UUID()
    let message: String
    let kind: Kind
}

@MainActor
final class VideoPlayerModel: ObservableObject {
    @Published private(set) var isPlaying = false
    @Published private(set) var hasStarted = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var bufferedTime: Double = 0
    @Published private(set) var isSaving = false
    @Published private(set) var playbackRate: Float = 1
    @Published private(set) var controlsVisible = true
    @Published private(set) var toast: PlayerToast?
    @Published var isShowingError = false
    @Published private(set) var errorMessage = ""

    let player: AVPlayer
    let videoURL: URL
    weak var surface: PlayerSurfaceView?

    private let asset: AVURLAsset
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var bufferObserver: NSKeyValueObservation?
    private var toastTask: Task<Void, Never>?
    private var hideTask: Task<Void, Never>?
    private var controlsHolds: Set<ControlsHold> = []
    private var isSeeking = false
    private var seekRevision = 0
    private var seekPending = false
    private var scrubSeekInFlight = false
    private var resumeAfterScrubbing = false
    private var frameDuration = 1.0 / 30.0

    enum ControlsHold: Hashable {
        case scrubbing, menu, sharing, inactive
    }

    init() {
        guard let url = Bundle.main.url(forResource: "Demo", withExtension: "mp4") else {
            fatalError("Demo.mp4 is missing from the app bundle.")
        }
        videoURL = url
        asset = AVURLAsset(url: url)
        let item = AVPlayerItem(asset: asset)
        player = AVPlayer(playerItem: item)
        player.actionAtItemEnd = .pause
        installObservers(for: item)
        // Match the opening preview to its source frame.
        let previewTime = CMTime(value: 23, timescale: 30)
        currentTime = previewTime.seconds
        seekPending = true
        player.seek(to: previewTime, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.seekRevision == 0 else { return }
                self.seekPending = false
            }
        }
        loadMediaInfo()
    }

    func togglePlayback() {
        guard !isSaving, !isSeeking else { return }
        if isPlaying {
            pause()
            return
        }
        if duration > 0, currentTime >= duration - frameDuration {
            seek(to: 0, resumePlayback: true)
        } else if seekPending {
            seek(to: currentTime, resumePlayback: true)
        } else {
            startPlayback()
        }
    }

    private func startPlayback() {
        guard !isSaving else { return }
        hasStarted = true
        player.playImmediately(atRate: playbackRate)
        isPlaying = true
        revealControls()
    }

    func pause() {
        player.pause()
        isPlaying = false
        hideTask?.cancel()
        controlsVisible = true
        if !isSeeking, !seekPending {
            let seconds = player.currentTime().seconds
            if seconds.isFinite { currentTime = min(max(seconds, 0), duration) }
        }
    }

    func toggleControls() {
        guard controlsHolds.isEmpty else { return }
        if controlsVisible {
            hideTask?.cancel()
            controlsVisible = false
        } else {
            revealControls()
        }
    }

    func revealControls() {
        controlsVisible = true
        hideTask?.cancel()
        guard isPlaying, controlsHolds.isEmpty else { return }
        hideTask = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(4)) } catch { return }
            guard !Task.isCancelled, let self, self.isPlaying,
                  !self.isSeeking, self.controlsHolds.isEmpty else { return }
            self.controlsVisible = false
        }
    }

    func setControlsHold(_ hold: ControlsHold, active: Bool) {
        if active {
            controlsHolds.insert(hold)
            revealControls()
        } else if controlsHolds.remove(hold) != nil {
            revealControls()
        }
    }

    func skip(seconds: Double) {
        guard !isSaving, !isSeeking else { return }
        seek(to: currentTime + seconds)
        revealControls()
    }

    func updateScrubValue(_ value: Double) {
        currentTime = boundedTime(value)
        if isSeeking { seekDuringScrubbing() }
    }

    private func seekDuringScrubbing() {
        guard !scrubSeekInFlight else { return }
        hasStarted = true
        let target = currentTime
        seekRevision += 1
        let revision = seekRevision
        seekPending = true
        scrubSeekInFlight = true
        let tolerance = CMTime(seconds: 0.08, preferredTimescale: 60000)
        player.seek(to: CMTime(seconds: target, preferredTimescale: 60000),
                    toleranceBefore: tolerance, toleranceAfter: tolerance) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.seekRevision == revision else { return }
                self.scrubSeekInFlight = false
                self.seekPending = false
                if self.isSeeking, self.currentTime != target {
                    self.seekDuringScrubbing()
                }
            }
        }
    }

    func setSeeking(_ active: Bool) {
        if active {
            guard !isSeeking else { return }
            resumeAfterScrubbing = isPlaying
            setControlsHold(.scrubbing, active: true)
            isSeeking = true
            pause()
        } else {
            guard isSeeking else { return }
            isSeeking = false
            scrubSeekInFlight = false
            seek(to: currentTime, resumePlayback: resumeAfterScrubbing)
            resumeAfterScrubbing = false
            setControlsHold(.scrubbing, active: false)
        }
    }

    private func boundedTime(_ seconds: Double) -> Double {
        min(max(seconds, 0), max(0, duration - frameDuration))
    }

    private func seek(to seconds: Double, resumePlayback: Bool = false) {
        hasStarted = true
        let target = boundedTime(seconds)
        currentTime = target
        seekRevision += 1
        let revision = seekRevision
        seekPending = true
        player.seek(to: CMTime(seconds: target, preferredTimescale: 60000),
                    toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
            Task { @MainActor [weak self] in
                guard let self, self.seekRevision == revision else { return }
                self.seekPending = false
                if finished, resumePlayback { self.startPlayback() }
            }
        }
    }

    func setPlaybackRate(_ rate: Float) {
        playbackRate = rate
        if isPlaying { player.rate = rate }
        revealControls()
    }

    func startPictureInPicture() {
        guard let surface else { return }
        if !isPlaying { togglePlayback() }
        Task {
            do {
                let session = AVAudioSession.sharedInstance()
                try session.setCategory(.playback, mode: .moviePlayback)
                try session.setActive(true)
            } catch {
                errorMessage = error.localizedDescription
                isShowingError = true
                return
            }
            if !(await surface.startPictureInPicture()) {
                errorMessage = "Picture in Picture is unavailable on this device."
                isShowingError = true
            }
        }
    }

    func saveVideoToPhotos() {
        guard !isSaving else { return }
        pause()
        isSaving = true
        PhotoLibraryWriter.saveVideo(videoURL) { [weak self] result in
            guard let self else { return }
            self.isSaving = false
            switch result {
            case .success:
                self.showToast("Video saved to Photos.", kind: .photo)
            case .failure(let error):
                self.errorMessage = error.localizedDescription
                self.isShowingError = true
            }
        }
    }

    func saveCurrentFrame() {
        guard !isSaving, !isSeeking, duration > 0 else { return }
        pause()
        isSaving = true
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        let target = boundedTime(floor(currentTime / frameDuration + 0.0001) * frameDuration)
        currentTime = target

        // Finish any outstanding scrub before extracting the selected source frame.
        seekRevision += 1
        seekPending = false
        Task { [weak self] in
            guard let self else { return }
            do {
                let time = CMTime(seconds: target, preferredTimescale: 60000)
                let finished = await self.player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
                guard finished else { throw CancellationError() }
                let image = try await FrameCaptureService.capture(url: self.videoURL, at: time)
                PhotoLibraryWriter.savePNG(image) { [weak self] result in
                    guard let self else { return }
                    self.isSaving = false
                    switch result {
                    case .success:
                        self.showToast("Video frame saved to Photos", kind: .photo)
                    case .failure(let error):
                        self.errorMessage = error.localizedDescription
                        self.isShowingError = true
                    }
                }
            } catch {
                self.isSaving = false
                self.errorMessage = "Could not save this frame: \(error.localizedDescription)"
                self.isShowingError = true
            }
        }
    }

    func frameForSharing() async -> UIImage? {
        guard !isSaving, !isSeeking, duration > 0 else { return nil }
        pause()
        isSaving = true
        defer { isSaving = false }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        let target = boundedTime(floor(currentTime / frameDuration + 0.0001) * frameDuration)
        currentTime = target
        seekRevision += 1
        seekPending = false
        do {
            let time = CMTime(seconds: target, preferredTimescale: 60000)
            let finished = await player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
            guard finished else { throw CancellationError() }
            return try await FrameCaptureService.capture(url: videoURL, at: time)
        } catch {
            errorMessage = "Could not share this frame: \(error.localizedDescription)"
            isShowingError = true
            return nil
        }
    }

    private func installObservers(for item: AVPlayerItem) {
        bufferObserver = item.observe(\.loadedTimeRanges, options: [.initial, .new]) { [weak self] item, _ in
            let ranges = item.loadedTimeRanges.map(\.timeRangeValue)
            Task { @MainActor [weak self] in
                guard let self else { return }
                let position = self.currentTime
                self.bufferedTime = ranges.compactMap { range -> Double? in
                    let start = range.start.seconds
                    let end = range.end.seconds
                    guard start.isFinite, end.isFinite, start <= position, end >= position else { return nil }
                    return end
                }.max() ?? position
            }
        }
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.1, preferredTimescale: 600),
            queue: .main
        ) { [weak self] time in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let seconds = time.seconds
                if !self.isSeeking, !self.seekPending, !self.isSaving, seconds.isFinite {
                    self.currentTime = max(0, seconds)
                }
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.isPlaying = false
                self.revealControls()
                self.currentTime = self.boundedTime(self.duration)
            }
        }
    }

    private func loadMediaInfo() {
        Task {
            do {
                let loadedDuration = try await asset.load(.duration)
                if loadedDuration.seconds.isFinite { duration = max(0, loadedDuration.seconds) }
                if let track = try await asset.loadTracks(withMediaType: .video).first {
                    let fps = try await track.load(.nominalFrameRate)
                    if fps > 0 { frameDuration = 1 / Double(fps) }
                }
            } catch {
                errorMessage = "Could not read the MP4: \(error.localizedDescription)"
                isShowingError = true
            }
        }
    }

    func saveSharedFrameToPhotos(_ image: UIImage) {
        guard !isSaving else { return }
        isSaving = true
        PhotoLibraryWriter.savePNG(image) { [weak self] result in
            guard let self else { return }
            self.isSaving = false
            switch result {
            case .success:
                self.showToast("Video frame saved to Photos", kind: .photo)
            case .failure(let error):
                self.errorMessage = error.localizedDescription
                self.isShowingError = true
            }
        }
    }

    func shareFrameToDemoChats(_ image: UIImage, chats: [String]) {
        guard !chats.isEmpty else { return }
        do {
            guard let data = image.pngData() else {
                throw CocoaError(.fileWriteUnknown)
            }
            let directory = URL.applicationSupportDirectory.appendingPathComponent("DemoShareOutbox", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let filename = "\(UUID().uuidString).png"
            try data.write(to: directory.appendingPathComponent(filename), options: .atomic)
            var outbox = UserDefaults.standard.dictionary(forKey: "demoVideoChatOutbox") as? [String: [String]] ?? [:]
            for chat in chats { outbox[chat, default: []].append(filename) }
            UserDefaults.standard.set(outbox, forKey: "demoVideoChatOutbox")
            showToast("video moment sending", kind: .photo)
        } catch {
            errorMessage = error.localizedDescription
            isShowingError = true
        }
    }

    func confirmSharedFrame(savedToPhotos: Bool) {
        showToast(savedToPhotos ? "Video frame saved to Photos" : "Image shared.", kind: .photo)
    }

    func confirmSharedVideo(savedToPhotos: Bool) {
        showToast(savedToPhotos ? "Video saved to Photos." : "Video shared.", kind: savedToPhotos ? .photo : .confirmation)
    }

    func shareVideoToDemoChats(_ chats: [String]) {
        guard !chats.isEmpty else { return }
        var outbox = UserDefaults.standard.dictionary(forKey: "demoVideoChatOutbox") as? [String: [String]] ?? [:]
        for chat in chats {
            outbox[chat, default: []].append(videoURL.lastPathComponent)
        }
        UserDefaults.standard.set(outbox, forKey: "demoVideoChatOutbox")
        showToast("Message sent", kind: .confirmation)
    }

    private func showToast(_ message: String, kind: PlayerToast.Kind = .confirmation) {
        toastTask?.cancel()
        toast = PlayerToast(message: message, kind: kind)
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
}
