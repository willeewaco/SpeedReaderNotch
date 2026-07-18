import AppKit
import SwiftUI
import Combine

/// Owns the borderless always-on-top panel that hugs the notch and hosts
/// the SwiftUI bar. Repositions itself when screens change or when the
/// user tweaks geometry settings.
@MainActor
final class NotchPanelController {

    private let panel: NSPanel
    private let settings: AppSettings
    private var cancellables: Set<AnyCancellable> = []

    init(engine: RSVPEngine, settings: AppSettings) {
        self.settings = settings

        panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]

        let root = NotchBarView(engine: engine, settings: settings)
        panel.contentView = NSHostingView(rootView: root)

        reposition()

        // Follow display changes (lid open/close, external monitors).
        NotificationCenter.default.publisher(for: NSApplication.didChangeScreenParametersNotification)
            .sink { [weak self] _ in self?.reposition() }
            .store(in: &cancellables)

        // Follow live edits to bar geometry settings.
        settings.objectWillChange
            .debounce(for: .milliseconds(50), scheduler: RunLoop.main)
            .sink { [weak self] _ in self?.reposition() }
            .store(in: &cancellables)
    }

    func show() {
        panel.orderFrontRegardless()
    }

    func hide() {
        panel.orderOut(nil)
    }

    private func reposition() {
        guard let screen = targetScreen else { return }
        panel.setFrame(NotchGeometry.panelFrame(on: screen, settings: settings), display: true)
    }

    /// Prefer the screen with a real notch; fall back to the main screen.
    private var targetScreen: NSScreen? {
        NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main
    }
}
