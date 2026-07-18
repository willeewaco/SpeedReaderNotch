import AppKit

/// Computes where the notch bar window goes. All size tuning comes from
/// `AppSettings` (barExtraWidth / barExtraHeight / expandedPanelHeight) so
/// the bar can be resized without touching layout code.
@MainActor
struct NotchGeometry {

    /// Physical notch size of the built-in display, or a synthetic stand-in
    /// on Macs/displays without one (so the app works everywhere).
    static func notchSize(on screen: NSScreen) -> CGSize {
        let topInset = screen.safeAreaInsets.top
        if topInset > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let width = screen.frame.width - left.width - right.width
            return CGSize(width: width, height: topInset)
        }
        // No physical notch: fake one roughly matching MacBook Pro proportions.
        return CGSize(width: 200, height: 32)
    }

    /// Window frame for the bar, in screen coordinates. The bar is exactly
    /// the notch's width and grows downward from it: word strip below the
    /// notch, then (on hover) the expanded controls. The window is always
    /// tall enough for the expanded state; the SwiftUI content inside
    /// animates between collapsed and expanded heights.
    static func panelFrame(on screen: NSScreen, settings: AppSettings) -> NSRect {
        let notch = notchSize(on: screen)
        let width = notch.width + settings.barExtraWidth
        let height = notch.height + settings.wordAreaHeight + settings.expandedPanelHeight
        return NSRect(
            x: screen.frame.midX - width / 2,
            y: screen.frame.maxY - height,
            width: width,
            height: height
        )
    }

    /// Height of the visible bar when collapsed (notch + word strip).
    static func collapsedBarHeight(on screen: NSScreen, settings: AppSettings) -> CGFloat {
        notchSize(on: screen).height + settings.wordAreaHeight
    }
}
