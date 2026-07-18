import Foundation

/// Parses the unpacked epub directories that Apple Books keeps on disk.
///
/// Pipeline:
/// 1. `META-INF/container.xml` → path of the OPF package document.
/// 2. OPF → metadata (title, author), manifest (id → file), spine (reading order).
/// 3. Each spine item's XHTML → plain-text paragraphs (see `XHTMLText`).
struct EPUBParser: TextSource {
    static let supportedExtensions = ["epub"]

    func parse(book: Book) throws -> ParsedBook {
        guard !book.isDRMProtected else { throw TextSourceError.drmProtected }

        let opfURL = try packageDocumentURL(in: book.url)
        guard let opfData = try? Data(contentsOf: opfURL) else {
            throw TextSourceError.malformed("can't read package document \(opfURL.lastPathComponent)")
        }
        let opf = OPFDocument(data: opfData)
        let opfDirectory = opfURL.deletingLastPathComponent()

        var chapters: [ParsedBook.Chapter] = []
        for href in opf.spineHrefs {
            let chapterURL = URL(string: href, relativeTo: opfDirectory)?.absoluteURL
                ?? opfDirectory.appendingPathComponent(href.removingPercentEncoding ?? href)
            guard let data = try? Data(contentsOf: chapterURL) else { continue }

            let paragraphs = XHTMLText.paragraphs(from: data)
            if !paragraphs.isEmpty {
                chapters.append(.init(title: nil, paragraphs: paragraphs))
            }
        }

        guard !chapters.isEmpty else {
            throw TextSourceError.malformed(
                "no readable chapters — if this book lives in iCloud, make sure it's downloaded")
        }
        return ParsedBook(book: book, chapters: chapters)
    }

    /// Locate the OPF package document. The spec says META-INF/container.xml
    /// points to it, but Apple Books sometimes strips container.xml and keeps
    /// the OPF at the epub root — so fall back to searching known locations.
    private func packageDocumentURL(in epubRoot: URL) throws -> URL {
        let containerURL = epubRoot.appendingPathComponent("META-INF/container.xml")
        if let data = try? Data(contentsOf: containerURL),
           let fullPath = ContainerXML.packagePath(from: data) {
            return epubRoot.appendingPathComponent(fullPath)
        }

        let fm = FileManager.default
        var candidates: [URL] = []
        for directory in [epubRoot,
                          epubRoot.appendingPathComponent("OEBPS"),
                          epubRoot.appendingPathComponent("OPS")] {
            if let files = try? fm.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
                candidates += files.filter { $0.pathExtension.lowercased() == "opf" }
            }
        }
        if let opf = candidates.first {
            return opf
        }
        throw TextSourceError.malformed("no OPF package document found")
    }
}

// MARK: - container.xml

/// Reads the `<rootfile full-path="…">` attribute out of META-INF/container.xml.
private enum ContainerXML {
    static func packagePath(from data: Data) -> String? {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.parse()
        return reader.fullPath
    }

    private final class Reader: NSObject, XMLParserDelegate {
        var fullPath: String?

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String]) {
            if localName(elementName) == "rootfile", fullPath == nil {
                fullPath = attributes["full-path"]
                parser.abortParsing()
            }
        }
    }
}

// MARK: - OPF package document

/// Metadata, manifest, and spine of an epub's OPF file.
struct OPFDocument {
    private(set) var title: String?
    private(set) var author: String?
    /// Chapter file hrefs (relative to the OPF), in reading order.
    private(set) var spineHrefs: [String] = []

    init(data: Data) {
        let reader = Reader()
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.parse()

        title = reader.title.isEmpty ? nil : reader.title.trimmingCharacters(in: .whitespacesAndNewlines)
        author = reader.author.isEmpty ? nil : reader.author.trimmingCharacters(in: .whitespacesAndNewlines)
        spineHrefs = reader.spine.compactMap { idref in
            guard let item = reader.manifest[idref] else { return nil }
            // Skip non-text resources and the TOC page.
            guard item.mediaType.contains("xhtml") || item.mediaType.contains("html") else { return nil }
            guard !item.properties.contains("nav") else { return nil }
            return item.href
        }
    }

    private final class Reader: NSObject, XMLParserDelegate {
        struct ManifestItem {
            let href: String
            let mediaType: String
            let properties: String
        }

        var title = ""
        var author = ""
        var manifest: [String: ManifestItem] = [:]
        var spine: [String] = []

        private var textTarget: ReferenceWritableKeyPath<Reader, String>?

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String]) {
            switch localName(elementName) {
            case "title" where title.isEmpty:
                textTarget = \.title
            case "creator" where author.isEmpty:
                textTarget = \.author
            case "item":
                if let id = attributes["id"], let href = attributes["href"] {
                    manifest[id] = ManifestItem(
                        href: href,
                        mediaType: attributes["media-type"] ?? "",
                        properties: attributes["properties"] ?? ""
                    )
                }
            case "itemref":
                if let idref = attributes["idref"], attributes["linear"]?.lowercased() != "no" {
                    spine.append(idref)
                }
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            guard let target = textTarget else { return }
            self[keyPath: target] += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?) {
            textTarget = nil
        }
    }
}

/// "dc:title" → "title"; XMLParser reports raw qualified names by default.
private func localName(_ elementName: String) -> String {
    elementName.split(separator: ":").last.map(String.init) ?? elementName
}
