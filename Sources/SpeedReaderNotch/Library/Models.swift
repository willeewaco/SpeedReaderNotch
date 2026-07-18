import Foundation

/// A book discovered in the Apple Books library folders.
struct Book: Identifiable, Equatable {
    /// Stable identity across launches — used as the key for reading progress.
    /// For epubs this is the folder/file name.
    let id: String
    let title: String
    let author: String?
    let url: URL
    /// Store purchases with DRM are listed but not readable.
    let isDRMProtected: Bool
}

/// A book's text, parsed and ready for tokenization.
struct ParsedBook {
    let book: Book
    let chapters: [Chapter]

    struct Chapter {
        let title: String?
        let paragraphs: [String]
    }

    /// Flat token stream across all chapters, in spine order.
    func allTokens() -> [WordToken] {
        Tokenizer.tokenize(paragraphs: chapters.flatMap(\.paragraphs))
    }

    /// Token stream plus where each chapter starts in it — the engine uses
    /// the markers for the table of contents and chapter jumps.
    func tokenizedContent() -> (tokens: [WordToken], markers: [ChapterMarker]) {
        var tokens: [WordToken] = []
        var markers: [ChapterMarker] = []
        for (index, chapter) in chapters.enumerated() {
            let chapterTokens = Tokenizer.tokenize(paragraphs: chapter.paragraphs)
            guard !chapterTokens.isEmpty else { continue }
            markers.append(ChapterMarker(
                title: chapter.title ?? "Chapter \(index + 1)",
                tokenStart: tokens.count
            ))
            tokens += chapterTokens
        }
        return (tokens, markers)
    }
}

/// A chapter's position in the flattened token stream.
struct ChapterMarker: Equatable {
    let title: String
    let tokenStart: Int
}
