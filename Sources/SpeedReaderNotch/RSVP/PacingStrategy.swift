import Foundation

/// Decides how long each word stays on screen. Swappable so alternative
/// pacing algorithms can be added without touching the engine.
protocol PacingStrategy {
    /// Display duration in seconds for `token` at the given base rate.
    func duration(for token: WordToken, wordsPerMinute: Double) -> TimeInterval
}

/// Fixed interval: every word gets exactly 60/WPM seconds.
struct FixedPacing: PacingStrategy {
    func duration(for token: WordToken, wordsPerMinute: Double) -> TimeInterval {
        60.0 / max(wordsPerMinute, 1)
    }
}

/// Punctuation- and length-aware pacing. All multipliers come from
/// `AppSettings` so they are user-tunable.
struct SmartPacing: PacingStrategy {
    let commaMultiplier: Double
    let sentenceMultiplier: Double
    let paragraphMultiplier: Double
    let longWordThreshold: Int
    let longWordMultiplier: Double

    @MainActor
    init(settings: AppSettings) {
        commaMultiplier = settings.commaPauseMultiplier
        sentenceMultiplier = settings.sentencePauseMultiplier
        paragraphMultiplier = settings.paragraphPauseMultiplier
        longWordThreshold = settings.longWordCharacterThreshold
        longWordMultiplier = settings.longWordPauseMultiplier
    }

    init(commaMultiplier: Double, sentenceMultiplier: Double, paragraphMultiplier: Double,
         longWordThreshold: Int, longWordMultiplier: Double) {
        self.commaMultiplier = commaMultiplier
        self.sentenceMultiplier = sentenceMultiplier
        self.paragraphMultiplier = paragraphMultiplier
        self.longWordThreshold = longWordThreshold
        self.longWordMultiplier = longWordMultiplier
    }

    func duration(for token: WordToken, wordsPerMinute: Double) -> TimeInterval {
        let base = 60.0 / max(wordsPerMinute, 1)
        var multiplier = 1.0
        if token.text.count >= longWordThreshold { multiplier = max(multiplier, longWordMultiplier) }
        if token.endsClause { multiplier = max(multiplier, commaMultiplier) }
        if token.endsSentence { multiplier = max(multiplier, sentenceMultiplier) }
        if token.endsParagraph { multiplier = max(multiplier, paragraphMultiplier) }
        return base * multiplier
    }
}
