import Foundation

/// Anything that can turn a file into readable text. EPUB is the first
/// implementation; PDF (PDFKit) and pasteboard capture can be added later
/// without touching the engine or UI.
protocol TextSource {
    /// File extensions this source can handle (lowercased, no dot).
    static var supportedExtensions: [String] { get }
    func parse(book: Book) throws -> ParsedBook
}

enum TextSourceError: Error, LocalizedError {
    case drmProtected
    case malformed(String)
    case notYetImplemented

    var errorDescription: String? {
        switch self {
        case .drmProtected: return "This book is DRM-protected and can't be read."
        case .malformed(let detail): return "Couldn't parse book: \(detail)"
        case .notYetImplemented: return "This format isn't supported yet."
        }
    }
}
