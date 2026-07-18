import Foundation

/// Remembers where the reader stopped in each book, plus which book was open
/// last (for resume-on-launch). Stored as a small JSON file in Application
/// Support so it's trivially inspectable and portable.
struct ProgressStore {

    struct Entry: Codable, Equatable {
        var wordIndex: Int
        var updatedAt: Date
    }

    private struct FileFormat: Codable {
        var entries: [String: Entry] = [:]   // key: Book.id
        var lastOpenedBookID: String?
    }

    private let fileURL: URL
    private var contents: FileFormat

    init(fileURL: URL = ProgressStore.defaultFileURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let decoded = try? JSONDecoder().decode(FileFormat.self, from: data) {
            contents = decoded
        } else {
            contents = FileFormat()
        }
    }

    static var defaultFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return appSupport
            .appendingPathComponent("SpeedReaderNotch", isDirectory: true)
            .appendingPathComponent("progress.json")
    }

    var lastOpenedBookID: String? {
        get { contents.lastOpenedBookID }
        set {
            contents.lastOpenedBookID = newValue
            persist()
        }
    }

    func position(for bookID: String) -> Int {
        contents.entries[bookID]?.wordIndex ?? 0
    }

    mutating func save(position: Int, for bookID: String) {
        contents.entries[bookID] = Entry(wordIndex: position, updatedAt: Date())
        persist()
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(contents)
            try data.write(to: fileURL, options: .atomic)
        } catch {
            NSLog("ProgressStore: failed to persist — \(error)")
        }
    }
}
