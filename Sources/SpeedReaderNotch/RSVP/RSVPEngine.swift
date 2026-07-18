import Foundation
import Combine

/// Drives the word stream: play/pause state, current word index, and the
/// per-word display timer. UI observes `currentToken` and `state`;
/// controls call `togglePlayPause()` / `rewind()`.
@MainActor
final class RSVPEngine: ObservableObject {

    enum State {
        case idle       // no content loaded
        case paused
        case playing
        case finished
    }

    @Published private(set) var state: State = .idle
    @Published private(set) var currentIndex: Int = 0
    @Published private(set) var tokens: [WordToken] = []
    @Published private(set) var chapterMarkers: [ChapterMarker] = []

    var currentToken: WordToken? {
        tokens.indices.contains(currentIndex) ? tokens[currentIndex] : nil
    }

    var progress: Double {
        tokens.isEmpty ? 0 : Double(currentIndex) / Double(tokens.count)
    }

    /// Fired whenever the index changes while playing — persistence hooks in here.
    var onPositionChange: ((Int) -> Void)?

    private let settings: AppSettings
    private var timer: Timer?

    init(settings: AppSettings) {
        self.settings = settings
    }

    private var pacing: PacingStrategy {
        settings.smartPacingEnabled ? SmartPacing(settings: settings) : FixedPacing()
    }

    // MARK: Content

    func load(tokens: [WordToken], markers: [ChapterMarker] = [], startingAt index: Int = 0) {
        stopTimer()
        self.tokens = tokens
        self.chapterMarkers = markers
        currentIndex = min(max(0, index), max(0, tokens.count - 1))
        state = tokens.isEmpty ? .idle : .paused
    }

    // MARK: Chapters

    /// Index into `chapterMarkers` of the chapter containing the current word.
    var currentChapterIndex: Int? {
        chapterMarkers.lastIndex { $0.tokenStart <= currentIndex }
    }

    var currentChapterTitle: String? {
        currentChapterIndex.map { chapterMarkers[$0].title }
    }

    func jump(toChapter index: Int) {
        guard chapterMarkers.indices.contains(index) else { return }
        seek(to: chapterMarkers[index].tokenStart)
    }

    // MARK: Transport

    func togglePlayPause() {
        switch state {
        case .playing: pause()
        case .paused: play()
        case .finished:
            currentIndex = 0
            play()
        case .idle: break
        }
    }

    func play() {
        guard state == .paused || state == .finished, !tokens.isEmpty else { return }
        state = .playing
        scheduleNextWord()
    }

    func pause() {
        guard state == .playing else { return }
        stopTimer()
        state = .paused
        onPositionChange?(currentIndex)
    }

    /// Jump back `settings.rewindWordCount` words (the ⟲10 button).
    func rewind() {
        rewind(words: settings.rewindWordCount)
    }

    func rewind(words: Int) {
        guard !tokens.isEmpty else { return }
        currentIndex = max(0, currentIndex - words)
        if state == .finished { state = .paused }
        if state == .playing {
            stopTimer()
            scheduleNextWord()
        }
        onPositionChange?(currentIndex)
    }

    func seek(to index: Int) {
        guard !tokens.isEmpty else { return }
        currentIndex = min(max(0, index), tokens.count - 1)
        if state == .playing {
            stopTimer()
            scheduleNextWord()
        }
        onPositionChange?(currentIndex)
    }

    // MARK: Timing

    private func scheduleNextWord() {
        guard let token = currentToken else { return }
        let interval = pacing.duration(for: token, wordsPerMinute: settings.wordsPerMinute)
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: false) { [weak self] _ in
            Task { @MainActor in self?.advance() }
        }
    }

    private func advance() {
        guard state == .playing else { return }
        if currentIndex + 1 < tokens.count {
            currentIndex += 1
            onPositionChange?(currentIndex)
            scheduleNextWord()
        } else {
            stopTimer()
            state = .finished
            onPositionChange?(currentIndex)
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}
