import Foundation

/// Optimal Recognition Point: the letter the eye should anchor on.
/// The display keeps this letter at a fixed horizontal position so the
/// reader's eyes never move between words.
enum ORP {

    /// Index of the anchor character within `word`, ignoring leading/trailing
    /// punctuation. `fraction` is how far into the word the anchor sits
    /// (see `AppSettings.orpFraction`; ~0.35 matches Spritz behavior).
    static func anchorIndex(for word: String, fraction: Double) -> Int {
        let letters = coreRange(of: word)
        guard !letters.isEmpty else { return max(0, (word.count - 1) / 2) }
        let offset = Int((Double(letters.count - 1) * fraction).rounded())
        return letters.lowerBound + offset
    }

    /// Split a word into (before, anchor, after) for rendering.
    static func split(word: String, fraction: Double) -> (before: String, anchor: String, after: String) {
        guard !word.isEmpty else { return ("", "", "") }
        let index = anchorIndex(for: word, fraction: fraction)
        let chars = Array(word)
        return (
            String(chars[0..<index]),
            String(chars[index]),
            String(chars[(index + 1)...])
        )
    }

    /// Range of the word's letters/digits, excluding surrounding punctuation
    /// like quotes and trailing periods, as character offsets.
    private static func coreRange(of word: String) -> Range<Int> {
        let chars = Array(word)
        var start = 0
        var end = chars.count
        while start < end, !chars[start].isLetter, !chars[start].isNumber { start += 1 }
        while end > start, !chars[end - 1].isLetter, !chars[end - 1].isNumber { end -= 1 }
        return start..<end
    }
}
