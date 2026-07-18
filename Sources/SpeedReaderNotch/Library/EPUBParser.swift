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
        let tocTitles = TOC.titlesByFile(opf: opf, opfDirectory: opfDirectory)

        var chapters: [ParsedBook.Chapter] = []
        for href in opf.spineHrefs {
            let chapterURL = resolve(href: href, against: opfDirectory)
            guard let data = try? Data(contentsOf: chapterURL) else { continue }

            let paragraphs = XHTMLText.paragraphs(from: data)
            if !paragraphs.isEmpty {
                chapters.append(.init(
                    title: tocTitles[chapterURL.standardizedFileURL.path],
                    paragraphs: paragraphs
                ))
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

/// Resolve a (possibly percent-encoded, relative) manifest href to a file URL.
private func resolve(href: String, against directory: URL) -> URL {
    URL(string: href, relativeTo: directory)?.absoluteURL
        ?? directory.appendingPathComponent(href.removingPercentEncoding ?? href)
}

// MARK: - Table of contents

/// Chapter titles from the book's navigation document (EPUB 3) or toc.ncx
/// (EPUB 2), keyed by the chapter file's standardized path.
private enum TOC {

    static func titlesByFile(opf: OPFDocument, opfDirectory: URL) -> [String: String] {
        var pairs: [(href: String, title: String)] = []
        var tocDirectory = opfDirectory

        if let navHref = opf.navHref {
            let navURL = resolve(href: navHref, against: opfDirectory)
            tocDirectory = navURL.deletingLastPathComponent()
            if let data = try? Data(contentsOf: navURL) {
                pairs = NavLinkReader.links(from: data)
            }
        }
        if pairs.isEmpty, let ncxHref = opf.ncxHref {
            let ncxURL = resolve(href: ncxHref, against: opfDirectory)
            tocDirectory = ncxURL.deletingLastPathComponent()
            if let data = try? Data(contentsOf: ncxURL) {
                pairs = NCXReader.links(from: data)
            }
        }

        // First TOC entry per file wins: later entries for the same file are
        // subsections (fragments) within the chapter.
        var titles: [String: String] = [:]
        for (href, title) in pairs where !title.isEmpty {
            let file = href.components(separatedBy: "#")[0]
            guard !file.isEmpty else { continue }
            let key = resolve(href: file, against: tocDirectory).standardizedFileURL.path
            if titles[key] == nil { titles[key] = title }
        }
        return titles
    }

    /// Pulls every `<a href>text</a>` out of an EPUB 3 nav document.
    private final class NavLinkReader: NSObject, XMLParserDelegate {
        private var pairs: [(String, String)] = []
        private var currentHref: String?
        private var buffer = ""

        static func links(from data: Data) -> [(String, String)] {
            let reader = NavLinkReader()
            let parser = XMLParser(data: data)
            parser.delegate = reader
            parser.parse()
            return reader.pairs
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String]) {
            if elementName.lowercased() == "a" {
                currentHref = attributes["href"]
                buffer = ""
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if currentHref != nil { buffer += string }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?) {
            guard elementName.lowercased() == "a", let href = currentHref else { return }
            pairs.append((href, collapse(buffer)))
            currentHref = nil
        }
    }

    /// Pulls navPoint label/content pairs out of an EPUB 2 toc.ncx.
    private final class NCXReader: NSObject, XMLParserDelegate {
        private var pairs: [(String, String)] = []
        private var buffer = ""
        private var capturingText = false
        private var pendingLabel: String?

        static func links(from data: Data) -> [(String, String)] {
            let reader = NCXReader()
            let parser = XMLParser(data: data)
            parser.delegate = reader
            parser.parse()
            return reader.pairs
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String]) {
            switch localName(elementName) {
            case "text":
                capturingText = true
                buffer = ""
            case "content":
                if let src = attributes["src"], let label = pendingLabel {
                    pairs.append((src, label))
                    pendingLabel = nil
                }
            default:
                break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if capturingText { buffer += string }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?) {
            if localName(elementName) == "text" {
                capturingText = false
                pendingLabel = collapse(buffer)
            }
        }
    }

    private static func collapse(_ text: String) -> String {
        text.components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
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
    /// EPUB 3 navigation document href, if declared.
    private(set) var navHref: String?
    /// EPUB 2 toc.ncx href, if declared.
    private(set) var ncxHref: String?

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
        navHref = reader.manifest.values.first { $0.properties.contains("nav") }?.href
        ncxHref = reader.manifest.values.first { $0.mediaType.contains("dtbncx") }?.href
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
