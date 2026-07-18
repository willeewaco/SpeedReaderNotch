import AppKit

/// Status-bar item: quick transport controls and the book library picker.
@MainActor
final class MenuBarController: NSObject {

    private let statusItem: NSStatusItem
    private let engine: RSVPEngine
    private let settings: AppSettings
    private var books: [Book]
    private let onSelectBook: (Book) -> Void

    init(engine: RSVPEngine, settings: AppSettings, books: [Book],
         onSelectBook: @escaping (Book) -> Void) {
        self.engine = engine
        self.settings = settings
        self.books = books
        self.onSelectBook = onSelectBook
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()

        statusItem.button?.image = NSImage(
            systemSymbolName: "book.fill",
            accessibilityDescription: "SpeedReaderNotch"
        )
        statusItem.menu = buildMenu()
    }

    func update(books: [Book]) {
        self.books = books
        statusItem.menu = buildMenu()
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        menu.addItem(makeItem("Play / Pause", action: #selector(togglePlayPause), keyEquivalent: "p"))
        menu.addItem(makeItem("Rewind", action: #selector(rewind), keyEquivalent: "r"))
        menu.addItem(.separator())

        let openBook = NSMenuItem(title: "Open Book", action: nil, keyEquivalent: "")
        openBook.submenu = buildBookSubmenu()
        menu.addItem(openBook)

        menu.addItem(.separator())
        menu.addItem(makeItem("Quit SpeedReaderNotch", action: #selector(quit), keyEquivalent: "q"))
        return menu
    }

    private func buildBookSubmenu() -> NSMenu {
        let submenu = NSMenu()
        if books.isEmpty {
            let empty = NSMenuItem(title: "No books found", action: nil, keyEquivalent: "")
            submenu.addItem(empty)
            return submenu
        }
        for (index, book) in books.enumerated() {
            let title = book.isDRMProtected ? "\(book.title) (DRM)" : book.title
            let item = NSMenuItem(
                title: title,
                // nil action = disabled; DRM books are listed but unreadable.
                action: book.isDRMProtected ? nil : #selector(openBook(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.tag = index
            submenu.addItem(item)
        }
        return submenu
    }

    private func makeItem(_ title: String, action: Selector?, keyEquivalent: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: keyEquivalent)
        item.target = self
        return item
    }

    @objc private func togglePlayPause() { engine.togglePlayPause() }
    @objc private func rewind() { engine.rewind() }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func openBook(_ sender: NSMenuItem) {
        guard books.indices.contains(sender.tag) else { return }
        onSelectBook(books[sender.tag])
    }
}
