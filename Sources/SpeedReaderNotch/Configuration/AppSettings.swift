import Foundation
import Combine

/// Central store for every user-tunable value in the app.
///
/// Rules:
/// - Every "magic number" that affects appearance or behavior lives here, not in the
///   code that uses it. New tunables get a `Default`, a `Key`, and a `@Published` property.
/// - Values persist to `UserDefaults` automatically and publish changes so SwiftUI
///   views and the RSVP engine react live.
/// - Inject a custom `UserDefaults` suite in tests.
@MainActor
final class AppSettings: ObservableObject {

    static let shared = AppSettings()

    /// Single source of truth for factory defaults (also used by `reset()`).
    enum Default {
        // Reading
        static let wordsPerMinute: Double = 300
        static let rewindWordCount: Int = 10

        // Pacing (multipliers applied to the base word interval)
        static let smartPacingEnabled = true
        static let commaPauseMultiplier: Double = 1.6
        static let sentencePauseMultiplier: Double = 2.2
        static let paragraphPauseMultiplier: Double = 3.0
        static let longWordCharacterThreshold: Int = 9
        static let longWordPauseMultiplier: Double = 1.3

        // Word display
        static let orpFraction: Double = 0.35        // where in the word the anchor letter sits
        static let highlightColorHex = "#FF3B30"     // the ORP letter
        static let wordColorHex = "#FFFFFF"
        static let fontName = ""                     // "" = system font
        static let fontSize: Double = 21

        // Notch bar geometry — the bar extends downward from the notch,
        // slightly wider than the notch itself.
        static let notchBackgroundColorHex = "#000000"
        static let barExtraWidth: Double = 50        // points added beside the notch (split between sides)
        static let wordAreaHeight: Double = 36       // strip below the notch where the word shows
        static let wordAnchorOffset: Double = -17    // shift of the ORP anchor from center, in points (~1.5 characters left)
        static let expandedPanelHeight: Double = 124
        static let bottomCornerRadius: Double = 14

        // Animation / interaction
        static let expandAnimationDuration: Double = 0.30
        static let hoverExpandDelay: Double = 0.10
    }

    private enum Key {
        static let wordsPerMinute = "wordsPerMinute"
        static let rewindWordCount = "rewindWordCount"
        static let smartPacingEnabled = "smartPacingEnabled"
        static let commaPauseMultiplier = "commaPauseMultiplier"
        static let sentencePauseMultiplier = "sentencePauseMultiplier"
        static let paragraphPauseMultiplier = "paragraphPauseMultiplier"
        static let longWordCharacterThreshold = "longWordCharacterThreshold"
        static let longWordPauseMultiplier = "longWordPauseMultiplier"
        static let orpFraction = "orpFraction"
        static let highlightColorHex = "highlightColorHex"
        static let wordColorHex = "wordColorHex"
        static let fontName = "fontName"
        static let fontSize = "fontSize"
        static let notchBackgroundColorHex = "notchBackgroundColorHex"
        static let barExtraWidth = "barExtraWidth"
        static let wordAreaHeight = "wordAreaHeight"
        static let wordAnchorOffset = "wordAnchorOffset"
        static let expandedPanelHeight = "expandedPanelHeight"
        static let bottomCornerRadius = "bottomCornerRadius"
        static let expandAnimationDuration = "expandAnimationDuration"
        static let hoverExpandDelay = "hoverExpandDelay"
    }

    private let defaults: UserDefaults

    // MARK: Reading

    @Published var wordsPerMinute: Double {
        didSet { defaults.set(wordsPerMinute, forKey: Key.wordsPerMinute) }
    }
    @Published var rewindWordCount: Int {
        didSet { defaults.set(rewindWordCount, forKey: Key.rewindWordCount) }
    }

    // MARK: Pacing

    @Published var smartPacingEnabled: Bool {
        didSet { defaults.set(smartPacingEnabled, forKey: Key.smartPacingEnabled) }
    }
    @Published var commaPauseMultiplier: Double {
        didSet { defaults.set(commaPauseMultiplier, forKey: Key.commaPauseMultiplier) }
    }
    @Published var sentencePauseMultiplier: Double {
        didSet { defaults.set(sentencePauseMultiplier, forKey: Key.sentencePauseMultiplier) }
    }
    @Published var paragraphPauseMultiplier: Double {
        didSet { defaults.set(paragraphPauseMultiplier, forKey: Key.paragraphPauseMultiplier) }
    }
    @Published var longWordCharacterThreshold: Int {
        didSet { defaults.set(longWordCharacterThreshold, forKey: Key.longWordCharacterThreshold) }
    }
    @Published var longWordPauseMultiplier: Double {
        didSet { defaults.set(longWordPauseMultiplier, forKey: Key.longWordPauseMultiplier) }
    }

    // MARK: Word display

    @Published var orpFraction: Double {
        didSet { defaults.set(orpFraction, forKey: Key.orpFraction) }
    }
    @Published var highlightColorHex: String {
        didSet { defaults.set(highlightColorHex, forKey: Key.highlightColorHex) }
    }
    @Published var wordColorHex: String {
        didSet { defaults.set(wordColorHex, forKey: Key.wordColorHex) }
    }
    @Published var fontName: String {
        didSet { defaults.set(fontName, forKey: Key.fontName) }
    }
    @Published var fontSize: Double {
        didSet { defaults.set(fontSize, forKey: Key.fontSize) }
    }

    // MARK: Notch bar geometry

    @Published var notchBackgroundColorHex: String {
        didSet { defaults.set(notchBackgroundColorHex, forKey: Key.notchBackgroundColorHex) }
    }
    @Published var barExtraWidth: Double {
        didSet { defaults.set(barExtraWidth, forKey: Key.barExtraWidth) }
    }
    @Published var wordAreaHeight: Double {
        didSet { defaults.set(wordAreaHeight, forKey: Key.wordAreaHeight) }
    }
    @Published var wordAnchorOffset: Double {
        didSet { defaults.set(wordAnchorOffset, forKey: Key.wordAnchorOffset) }
    }
    @Published var expandedPanelHeight: Double {
        didSet { defaults.set(expandedPanelHeight, forKey: Key.expandedPanelHeight) }
    }
    @Published var bottomCornerRadius: Double {
        didSet { defaults.set(bottomCornerRadius, forKey: Key.bottomCornerRadius) }
    }

    // MARK: Animation / interaction

    @Published var expandAnimationDuration: Double {
        didSet { defaults.set(expandAnimationDuration, forKey: Key.expandAnimationDuration) }
    }
    @Published var hoverExpandDelay: Double {
        didSet { defaults.set(hoverExpandDelay, forKey: Key.hoverExpandDelay) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        wordsPerMinute = defaults.double(forKey: Key.wordsPerMinute, or: Default.wordsPerMinute)
        rewindWordCount = defaults.integer(forKey: Key.rewindWordCount, or: Default.rewindWordCount)
        smartPacingEnabled = defaults.bool(forKey: Key.smartPacingEnabled, or: Default.smartPacingEnabled)
        commaPauseMultiplier = defaults.double(forKey: Key.commaPauseMultiplier, or: Default.commaPauseMultiplier)
        sentencePauseMultiplier = defaults.double(forKey: Key.sentencePauseMultiplier, or: Default.sentencePauseMultiplier)
        paragraphPauseMultiplier = defaults.double(forKey: Key.paragraphPauseMultiplier, or: Default.paragraphPauseMultiplier)
        longWordCharacterThreshold = defaults.integer(forKey: Key.longWordCharacterThreshold, or: Default.longWordCharacterThreshold)
        longWordPauseMultiplier = defaults.double(forKey: Key.longWordPauseMultiplier, or: Default.longWordPauseMultiplier)
        orpFraction = defaults.double(forKey: Key.orpFraction, or: Default.orpFraction)
        highlightColorHex = defaults.string(forKey: Key.highlightColorHex) ?? Default.highlightColorHex
        wordColorHex = defaults.string(forKey: Key.wordColorHex) ?? Default.wordColorHex
        fontName = defaults.string(forKey: Key.fontName) ?? Default.fontName
        fontSize = defaults.double(forKey: Key.fontSize, or: Default.fontSize)
        notchBackgroundColorHex = defaults.string(forKey: Key.notchBackgroundColorHex) ?? Default.notchBackgroundColorHex
        barExtraWidth = defaults.double(forKey: Key.barExtraWidth, or: Default.barExtraWidth)
        wordAreaHeight = defaults.double(forKey: Key.wordAreaHeight, or: Default.wordAreaHeight)
        wordAnchorOffset = defaults.double(forKey: Key.wordAnchorOffset, or: Default.wordAnchorOffset)
        expandedPanelHeight = defaults.double(forKey: Key.expandedPanelHeight, or: Default.expandedPanelHeight)
        bottomCornerRadius = defaults.double(forKey: Key.bottomCornerRadius, or: Default.bottomCornerRadius)
        expandAnimationDuration = defaults.double(forKey: Key.expandAnimationDuration, or: Default.expandAnimationDuration)
        hoverExpandDelay = defaults.double(forKey: Key.hoverExpandDelay, or: Default.hoverExpandDelay)
    }

    /// Restore every setting to factory defaults.
    func reset() {
        wordsPerMinute = Default.wordsPerMinute
        rewindWordCount = Default.rewindWordCount
        smartPacingEnabled = Default.smartPacingEnabled
        commaPauseMultiplier = Default.commaPauseMultiplier
        sentencePauseMultiplier = Default.sentencePauseMultiplier
        paragraphPauseMultiplier = Default.paragraphPauseMultiplier
        longWordCharacterThreshold = Default.longWordCharacterThreshold
        longWordPauseMultiplier = Default.longWordPauseMultiplier
        orpFraction = Default.orpFraction
        highlightColorHex = Default.highlightColorHex
        wordColorHex = Default.wordColorHex
        fontName = Default.fontName
        fontSize = Default.fontSize
        notchBackgroundColorHex = Default.notchBackgroundColorHex
        barExtraWidth = Default.barExtraWidth
        wordAreaHeight = Default.wordAreaHeight
        wordAnchorOffset = Default.wordAnchorOffset
        expandedPanelHeight = Default.expandedPanelHeight
        bottomCornerRadius = Default.bottomCornerRadius
        expandAnimationDuration = Default.expandAnimationDuration
        hoverExpandDelay = Default.hoverExpandDelay
    }
}

private extension UserDefaults {
    func double(forKey key: String, or fallback: Double) -> Double {
        object(forKey: key) == nil ? fallback : double(forKey: key)
    }
    func integer(forKey key: String, or fallback: Int) -> Int {
        object(forKey: key) == nil ? fallback : integer(forKey: key)
    }
    func bool(forKey key: String, or fallback: Bool) -> Bool {
        object(forKey: key) == nil ? fallback : bool(forKey: key)
    }
}
