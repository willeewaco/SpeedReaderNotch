import Foundation

/// Extracts plain-text paragraphs from an epub chapter's XHTML.
///
/// Strategy: parse as XML (epub chapters are XHTML, usually well-formed),
/// flushing a paragraph at every block-level tag boundary. If the file turns
/// out not to be valid XML (stray HTML entities, unclosed tags), fall back
/// to regex tag-stripping so a slightly-broken book still reads.
enum XHTMLText {

    static func paragraphs(from data: Data) -> [String] {
        if let viaXML = XMLTextExtractor.extract(data) {
            return viaXML
        }
        guard let html = String(data: data, encoding: .utf8) else { return [] }
        return fallbackStrip(html)
    }

    // MARK: XML path

    private final class XMLTextExtractor: NSObject, XMLParserDelegate {
        private static let blockTags: Set<String> = [
            "p", "h1", "h2", "h3", "h4", "h5", "h6", "li", "blockquote",
            "dt", "dd", "figcaption", "caption", "td", "th", "pre", "div",
        ]
        private static let skipTags: Set<String> = ["head", "style", "script", "svg"]

        private var paragraphs: [String] = []
        private var buffer = ""
        private var skipDepth = 0

        static func extract(_ data: Data) -> [String]? {
            guard let raw = String(data: data, encoding: .utf8) else { return nil }
            // XMLParser only knows the five XML entities; translate common
            // HTML ones first. Anything unknown left over fails the parse
            // and we take the fallback path.
            let text = decodeHTMLEntities(in: raw, includeXMLCore: false)

            let extractor = XMLTextExtractor()
            let parser = XMLParser(data: Data(text.utf8))
            parser.delegate = extractor
            guard parser.parse() else { return nil }
            extractor.flush()
            return extractor.paragraphs
        }

        func parser(_ parser: XMLParser, didStartElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?,
                    attributes: [String: String]) {
            let tag = elementName.lowercased()
            if Self.skipTags.contains(tag) { skipDepth += 1 }
            if Self.blockTags.contains(tag) { flush() }
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String,
                    namespaceURI: String?, qualifiedName: String?) {
            let tag = elementName.lowercased()
            if Self.skipTags.contains(tag) { skipDepth = max(0, skipDepth - 1) }
            if Self.blockTags.contains(tag) { flush() }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if skipDepth == 0 { buffer += string }
        }

        private func flush() {
            let paragraph = buffer
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            if !paragraph.isEmpty { paragraphs.append(paragraph) }
            buffer = ""
        }
    }

    // MARK: Fallback path

    static func fallbackStrip(_ html: String) -> [String] {
        var text = html
        for tag in ["head", "style", "script", "svg"] {
            text = text.replacingOccurrences(
                of: "(?is)<\(tag)[^>]*>.*?</\(tag)>", with: " ", options: .regularExpression)
        }
        text = text.replacingOccurrences(
            of: "(?i)<(br|/p|/div|/h[1-6]|/li|/blockquote|/td|/th|/dd|/dt)[^>]*>",
            with: "\n", options: .regularExpression)
        text = text.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        text = decodeHTMLEntities(in: text, includeXMLCore: true)

        return text
            .components(separatedBy: "\n")
            .map { line in
                line.components(separatedBy: .whitespacesAndNewlines)
                    .filter { !$0.isEmpty }
                    .joined(separator: " ")
            }
            .filter { !$0.isEmpty }
    }

    // MARK: Entities

    private static let namedEntities: [String: String] = [
        "&nbsp;": "\u{00A0}", "&ensp;": " ", "&emsp;": " ", "&thinsp;": " ",
        "&mdash;": "—", "&ndash;": "–", "&shy;": "",
        "&lsquo;": "\u{2018}", "&rsquo;": "\u{2019}",
        "&ldquo;": "\u{201C}", "&rdquo;": "\u{201D}",
        "&hellip;": "…", "&copy;": "©", "&reg;": "®", "&trade;": "™",
    ]

    /// Replace common named HTML entities and numeric references. The five
    /// core XML entities are only decoded when `includeXMLCore` (the fallback
    /// path); the XML parser handles them itself.
    static func decodeHTMLEntities(in text: String, includeXMLCore: Bool) -> String {
        guard text.contains("&") else { return text }
        var result = text
        for (entity, replacement) in namedEntities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        if includeXMLCore {
            // Numeric references: &#8212; and &#x2014;
            while let range = result.range(of: "&#x?[0-9a-fA-F]+;", options: .regularExpression) {
                let body = result[range].dropFirst(2).dropLast()
                let scalarValue = body.hasPrefix("x") || body.hasPrefix("X")
                    ? UInt32(body.dropFirst(), radix: 16)
                    : UInt32(body)
                let replacement = scalarValue.flatMap(Unicode.Scalar.init).map { String(Character($0)) } ?? ""
                result.replaceSubrange(range, with: replacement)
            }
            for (entity, replacement) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&amp;", "&")] {
                result = result.replacingOccurrences(of: entity, with: replacement)
            }
        }
        return result
    }
}
