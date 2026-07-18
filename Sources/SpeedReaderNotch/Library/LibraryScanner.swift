import Foundation

/// Discovers books in the Apple Books storage folders.
struct LibraryScanner {

    /// The two places Books keeps content:
    /// - iCloud Drive folder: books the user added themselves (usually DRM-free).
    /// - BKAgentService container: Books Store downloads (usually DRM-protected).
    static var defaultSearchURLs: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [
            home.appendingPathComponent("Library/Mobile Documents/iCloud~com~apple~iBooks/Documents"),
            home.appendingPathComponent("Library/Containers/com.apple.BKAgentService/Data/Documents/iBooks/Books"),
        ]
    }

    let searchURLs: [URL]

    init(searchURLs: [URL] = LibraryScanner.defaultSearchURLs) {
        self.searchURLs = searchURLs
    }

    /// All epubs found, DRM-protected ones included (the UI greys them out).
    func scan() -> [Book] {
        let fm = FileManager.default
        var books: [Book] = []
        for directory in searchURLs {
            guard let contents = try? fm.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in contents where url.pathExtension.lowercased() == "epub" {
                let name = url.deletingPathExtension().lastPathComponent
                books.append(Book(
                    id: url.lastPathComponent,
                    title: name,
                    author: nil,   // filled in by EPUBParser metadata later
                    url: url,
                    isDRMProtected: hasDRM(epubAt: url)
                ))
            }
        }
        return books.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    /// Apple's DRM leaves an encryption manifest inside the epub.
    private func hasDRM(epubAt url: URL) -> Bool {
        let encryptionXML = url.appendingPathComponent("META-INF/encryption.xml")
        return FileManager.default.fileExists(atPath: encryptionXML.path)
    }
}
