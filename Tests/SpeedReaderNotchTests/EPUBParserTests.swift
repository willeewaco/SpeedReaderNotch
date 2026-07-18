import XCTest
@testable import SpeedReaderNotch

final class EPUBParserTests: XCTestCase {

    private var epubURL: URL!

    override func setUpWithError() throws {
        // Build a minimal unpacked epub, the same shape Apple Books stores.
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("SpeedReaderNotchTests-\(UUID().uuidString)")
            .appendingPathComponent("Fixture.epub")
        epubURL = root

        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("META-INF"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("OEBPS"), withIntermediateDirectories: true)

        try write("""
        <?xml version="1.0"?>
        <container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
          <rootfiles>
            <rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/>
          </rootfiles>
        </container>
        """, to: "META-INF/container.xml")

        // Manifest deliberately lists ch2 before ch1; the spine defines true order.
        try write("""
        <?xml version="1.0"?>
        <package xmlns="http://www.idpf.org/2007/opf" xmlns:dc="http://purl.org/dc/elements/1.1/" version="3.0">
          <metadata>
            <dc:title>Fixture Book</dc:title>
            <dc:creator>Test Author</dc:creator>
          </metadata>
          <manifest>
            <item id="ch2" href="ch2.xhtml" media-type="application/xhtml+xml"/>
            <item id="ch1" href="ch1.xhtml" media-type="application/xhtml+xml"/>
            <item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>
            <item id="css" href="style.css" media-type="text/css"/>
            <item id="extra" href="extra.xhtml" media-type="application/xhtml+xml"/>
          </manifest>
          <spine>
            <itemref idref="ch1"/>
            <itemref idref="ch2"/>
            <itemref idref="nav"/>
            <itemref idref="extra" linear="no"/>
          </spine>
        </package>
        """, to: "OEBPS/content.opf")

        try write("""
        <?xml version="1.0"?>
        <html xmlns="http://www.w3.org/1999/xhtml">
          <head><title>Chapter One</title><style>p { color: red; }</style></head>
          <body>
            <h1>Chapter One</h1>
            <p>The first paragraph of the story.</p>
            <p>A second&nbsp;paragraph &mdash; with entities.</p>
          </body>
        </html>
        """, to: "OEBPS/ch1.xhtml")

        try write("""
        <?xml version="1.0"?>
        <html xmlns="http://www.w3.org/1999/xhtml">
          <body><p>Chapter two begins here.</p></body>
        </html>
        """, to: "OEBPS/ch2.xhtml")

        try write("""
        <?xml version="1.0"?>
        <html xmlns="http://www.w3.org/1999/xhtml">
          <body><nav><ol><li><a href="ch1.xhtml">Chapter One</a></li></ol></nav></body>
        </html>
        """, to: "OEBPS/nav.xhtml")

        try write("<html><body><p>Should never appear (non-linear).</p></body></html>", to: "OEBPS/extra.xhtml")
        try write("p { color: red; }", to: "OEBPS/style.css")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: epubURL.deletingLastPathComponent())
    }

    private func write(_ content: String, to relativePath: String) throws {
        try content.write(to: epubURL.appendingPathComponent(relativePath), atomically: true, encoding: .utf8)
    }

    private var fixtureBook: Book {
        Book(id: "Fixture.epub", title: "Fixture", author: nil, url: epubURL, isDRMProtected: false)
    }

    // MARK: Tests

    func testParsesChaptersInSpineOrder() throws {
        let parsed = try EPUBParser().parse(book: fixtureBook)

        XCTAssertEqual(parsed.chapters.count, 2, "nav and non-linear items should be skipped")
        XCTAssertEqual(parsed.chapters[0].paragraphs.first, "Chapter One")
        XCTAssertEqual(parsed.chapters[0].paragraphs[1], "The first paragraph of the story.")
        XCTAssertEqual(parsed.chapters[1].paragraphs, ["Chapter two begins here."])
    }

    func testDecodesHTMLEntities() throws {
        let parsed = try EPUBParser().parse(book: fixtureBook)
        let entityParagraph = parsed.chapters[0].paragraphs[2]
        XCTAssertTrue(entityParagraph.contains("—"), "mdash should decode: \(entityParagraph)")
        XCTAssertFalse(entityParagraph.contains("&"), "no raw entities should remain: \(entityParagraph)")
    }

    func testStyleAndHeadContentExcluded() throws {
        let parsed = try EPUBParser().parse(book: fixtureBook)
        let allText = parsed.chapters.flatMap(\.paragraphs).joined(separator: " ")
        XCTAssertFalse(allText.contains("color: red"))
    }

    func testTokenStreamSpansChapters() throws {
        let tokens = try EPUBParser().parse(book: fixtureBook).allTokens()
        XCTAssertEqual(tokens.last?.text, "here.")
        XCTAssertTrue(tokens.last!.endsSentence)
    }

    /// Apple Books sometimes strips container.xml and moves the OPF to the
    /// epub root — the parser must still find it.
    func testParsesAppleRestructuredLayout() throws {
        let fm = FileManager.default
        try fm.removeItem(at: epubURL.appendingPathComponent("META-INF/container.xml"))
        try fm.moveItem(
            at: epubURL.appendingPathComponent("OEBPS/content.opf"),
            to: epubURL.appendingPathComponent("content.opf")
        )
        for file in ["ch1.xhtml", "ch2.xhtml", "nav.xhtml", "extra.xhtml"] {
            try fm.moveItem(
                at: epubURL.appendingPathComponent("OEBPS/\(file)"),
                to: epubURL.appendingPathComponent(file)
            )
        }

        let parsed = try EPUBParser().parse(book: fixtureBook)
        XCTAssertEqual(parsed.chapters.count, 2)
        XCTAssertEqual(parsed.chapters[1].paragraphs, ["Chapter two begins here."])
    }

    func testDRMBookThrows() throws {
        try write("<encryption/>", to: "META-INF/encryption.xml")
        let scanned = LibraryScanner(searchURLs: [epubURL.deletingLastPathComponent()]).scan()
        XCTAssertEqual(scanned.count, 1)
        XCTAssertTrue(scanned[0].isDRMProtected, "scanner should flag encryption.xml")

        XCTAssertThrowsError(try EPUBParser().parse(book: scanned[0])) { error in
            guard case TextSourceError.drmProtected = error else {
                return XCTFail("expected drmProtected, got \(error)")
            }
        }
    }

    func testScannerFindsFixture() {
        let scanned = LibraryScanner(searchURLs: [epubURL.deletingLastPathComponent()]).scan()
        XCTAssertEqual(scanned.map(\.id), ["Fixture.epub"])
        XCTAssertFalse(scanned[0].isDRMProtected)
    }

    func testFallbackStripHandlesBrokenHTML() {
        let broken = "<html><body><p>First line<br>still first paragraph<p>Unclosed &amp; messy &#8212; yes</body></html>"
        let paragraphs = XHTMLText.fallbackStrip(broken)
        let joined = paragraphs.joined(separator: "\n")
        XCTAssertTrue(joined.contains("First line"))
        XCTAssertTrue(joined.contains("Unclosed & messy — yes"))
    }

    /// End-to-end against the user's real Apple Books library; skipped when absent (e.g. CI).
    func testParsesRealLibraryBookIfAvailable() throws {
        let candidates = LibraryScanner().scan().filter { !$0.isDRMProtected }
        try XCTSkipIf(candidates.isEmpty, "no DRM-free books in the local Apple Books library")

        let book = candidates[0]
        let parsed = try EPUBParser().parse(book: book)
        let tokens = parsed.allTokens()

        XCTAssertGreaterThan(parsed.chapters.count, 1, "\(book.title) should have multiple chapters")
        XCTAssertGreaterThan(tokens.count, 5_000, "\(book.title) should produce a substantial token stream")
    }
}
