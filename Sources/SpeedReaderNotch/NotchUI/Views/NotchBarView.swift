import SwiftUI

/// The black bar that visually extends the notch downward, slightly wider
/// than the notch itself. The top portion sits behind the notch's dead
/// pixels and the current word shows in a strip just below. On hover the bar
/// grows further down to reveal controls. Click anywhere to play/pause.
struct NotchBarView: View {
    @ObservedObject var engine: RSVPEngine
    @ObservedObject var settings: AppSettings

    @State private var isHovered = false

    private var theme: Theme { Theme(settings: settings) }

    private var notchHeight: CGFloat {
        NotchGeometry.notchSize(on: NSScreen.main ?? NSScreen.screens[0]).height
    }

    var body: some View {
        VStack(spacing: 0) {
            bar
            Spacer(minLength: 0)   // pin the bar to the top of the panel window
        }
    }

    private var bar: some View {
        VStack(spacing: 0) {
            // Behind the physical notch — nothing visible renders here.
            Color.clear.frame(height: notchHeight)

            WordDisplayView(engine: engine, settings: settings)
                .frame(height: settings.wordAreaHeight)

            if isHovered {
                ExpandedControlsView(engine: engine, settings: settings)
                    .frame(height: settings.expandedPanelHeight)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
        .background(theme.notchBackground)
        .clipShape(
            UnevenRoundedRectangle(
                bottomLeadingRadius: settings.bottomCornerRadius,
                bottomTrailingRadius: settings.bottomCornerRadius
            )
        )
        .contentShape(Rectangle())
        .onTapGesture { engine.togglePlayPause() }
        .onHover { hovering in
            withAnimation(.spring(duration: settings.expandAnimationDuration)) {
                isHovered = hovering
            }
        }
    }
}

/// The ⟲10-style button (SF Symbol `gobackward.10`); count follows
/// `settings.rewindWordCount`, falling back to the plain symbol for
/// counts without a dedicated glyph.
struct RewindButton: View {
    @ObservedObject var engine: RSVPEngine
    @ObservedObject var settings: AppSettings

    private var symbolName: String {
        let dedicated = [5, 10, 15, 30, 45, 60, 75, 90]
        return dedicated.contains(settings.rewindWordCount)
            ? "gobackward.\(settings.rewindWordCount)"
            : "gobackward"
    }

    var body: some View {
        Button {
            engine.rewind()
        } label: {
            Image(systemName: symbolName)
                .font(.system(size: settings.fontSize * 0.7, weight: .medium))
                .foregroundStyle(Theme(settings: settings).wordColor.opacity(0.85))
        }
        .buttonStyle(.plain)
        .disabled(engine.state == .idle)
    }
}

/// One word, split around its ORP anchor letter. The anchor is tinted with
/// the highlight color and held at a fixed horizontal position so the
/// reader's eyes never move.
struct WordDisplayView: View {
    @ObservedObject var engine: RSVPEngine
    @ObservedObject var settings: AppSettings

    var body: some View {
        let theme = Theme(settings: settings)
        let word = engine.currentToken?.text ?? ""
        let parts = ORP.split(word: word, fraction: settings.orpFraction)

        // Fixed-anchor layout: `before` trails right toward the anchor,
        // `after` leads left from it, anchor stays centered.
        HStack(spacing: 0) {
            Text(parts.before)
                .foregroundStyle(theme.wordColor)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Text(parts.anchor)
                .foregroundStyle(theme.highlightColor)
            Text(parts.after)
                .foregroundStyle(theme.wordColor)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(theme.wordFont)
        .lineLimit(1)
        .minimumScaleFactor(0.5)   // long words shrink rather than clip
        .offset(x: settings.wordAnchorOffset)
        .padding(.horizontal, 10)
    }
}
