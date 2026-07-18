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
}
