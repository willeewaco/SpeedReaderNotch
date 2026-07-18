import SwiftUI

/// Controls revealed when the notch bar is hovered: WPM, progress, and
/// (later) the book picker.
struct ExpandedControlsView: View {
    @ObservedObject var engine: RSVPEngine
    @ObservedObject var settings: AppSettings

    var body: some View {
        let theme = Theme(settings: settings)
        VStack(spacing: 8) {
            ProgressView(value: engine.progress)
                .tint(theme.highlightColor)

            HStack {
                Image(systemName: "tortoise")
                Slider(value: $settings.wordsPerMinute, in: 100...900, step: 25)
                Image(systemName: "hare")
                Text("\(Int(settings.wordsPerMinute)) wpm")
                    .font(.caption.monospacedDigit())
                    .frame(width: 64, alignment: .trailing)
            }

            HStack {
                Button {
                    engine.rewind()
                } label: {
                    Image(systemName: "gobackward.10")
                }
                Button {
                    engine.togglePlayPause()
                } label: {
                    Image(systemName: engine.state == .playing ? "pause.fill" : "play.fill")
                }
                Spacer()
                // TODO(step 4 of build plan): book picker button.
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(theme.wordColor.opacity(0.9))
        .padding(.horizontal, 16)
        .padding(.bottom, 10)
    }
}
