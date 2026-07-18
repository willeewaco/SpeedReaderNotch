import Foundation

/// One displayable word plus the punctuation context the pacing strategy needs.
struct WordToken: Equatable {
    let text: String
    let endsClause: Bool      // trailing comma, semicolon, colon
    let endsSentence: Bool    // trailing period, question mark, exclamation, ellipsis
    let endsParagraph: Bool
}

enum Tokenizer {

    /// Split paragraphs of plain text into an ordered token stream.
    /// Each element of `paragraphs` is one paragraph of prose.
    static func tokenize(paragraphs: [String]) -> [WordToken] {
        var tokens: [WordToken] = []
        for paragraph in paragraphs {
            let words = paragraph
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
            for (index, word) in words.enumerated() {
                let isLast = index == words.count - 1
                let trailing = word.trimmingCharacters(in: CharacterSet.punctuationCharacters.inverted)
                tokens.append(WordToken(
                    text: word,
                    endsClause: trailing.contains(where: { ",;:".contains($0) }),
                    endsSentence: trailing.contains(where: { ".!?…".contains($0) }),
                    endsParagraph: isLast
                ))
            }
        }
        return tokens
    }

    static func tokenize(text: String) -> [WordToken] {
        let paragraphs = text
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return tokenize(paragraphs: paragraphs)
    }
}
