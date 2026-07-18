import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private var settings: AppSettings!
    private var engine: RSVPEngine!
    private var progressStore = ProgressStore()
    private var notchPanel: NotchPanelController!
    private var menuBar: MenuBarController!
    private var books: [Book] = []

    /// The book currently loaded, for progress-keying. Nil in demo mode.
    private var currentBookID: String?

    func applicationDidFinishLaunching(_ notification: Notification) {
        settings = AppSettings.shared
        engine = RSVPEngine(settings: settings)

        engine.onPositionChange = { [weak self] index in
            guard let self, let bookID = self.currentBookID else { return }
            self.progressStore.save(position: index, for: bookID)
        }

        books = LibraryScanner().scan()

        notchPanel = NotchPanelController(engine: engine, settings: settings)
        menuBar = MenuBarController(engine: engine, settings: settings, books: books) { [weak self] book in
            self?.open(book: book)
        }

        // Resume the last-open book, or show demo text until one is picked.
        if let lastID = progressStore.lastOpenedBookID,
           let lastBook = books.first(where: { $0.id == lastID && !$0.isDRMProtected }) {
            open(book: lastBook)
        } else {
            loadDemoContent()
        }

        notchPanel.show()
    }

    private func open(book: Book) {
        let parser = EPUBParser()
        Task { [weak self] in
            do {
                // Parsing a whole book takes a moment; keep it off the main thread.
                let (tokens, markers) = try await Task.detached(priority: .userInitiated) {
                    try parser.parse(book: book).tokenizedContent()
                }.value
                self?.didLoad(book: book, tokens: tokens, markers: markers)
            } catch {
                NSLog("Failed to open \(book.title): \(error.localizedDescription)")
                self?.showOpenFailure(book: book, error: error)
            }
        }
    }

    private func didLoad(book: Book, tokens: [WordToken], markers: [ChapterMarker]) {
        currentBookID = book.id
        progressStore.lastOpenedBookID = book.id
        engine.load(tokens: tokens, markers: markers, startingAt: progressStore.position(for: book.id))
    }

    private func showOpenFailure(book: Book, error: Error) {
        let alert = NSAlert()
        alert.messageText = "Couldn't open “\(book.title)”"
        alert.informativeText = error.localizedDescription
        alert.alertStyle = .warning
        alert.runModal()
    }

    /// Placeholder content until a book is opened.
    private func loadDemoContent() {
        let sample = """
        Welcome to SpeedReaderNotch. Click the bar to play or pause. \
        Hover to reveal speed and progress controls, and use the rewind \
        button to jump back ten words. Pick a book from the menu bar icon \
        to start reading!
        """
        currentBookID = nil
        engine.load(tokens: Tokenizer.tokenize(text: sample))
    }
}
