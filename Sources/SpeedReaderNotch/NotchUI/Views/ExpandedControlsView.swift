import SwiftUI

/// Controls revealed when the notch bar is hovered: transport (play/pause,
/// rewind), WPM, and progress. Laid out for the notch's narrow width.
struct ExpandedControlsView: View {
    @ObservedObject var engine: RSVPEngine
    @ObservedObject var settings: AppSettings

    var body: some View {
        let theme = Theme(settings: settings)
        VStack(spacing: 10) {
            if let chapter = engine.currentChapterTitle {
                Text(chapter)
                    .font(.caption2)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .opacity(0.7)
            }

            HStack(spacing: 18) {
                RewindButton(engine: engine, settings: settings)
                Button {
                    engine.togglePlayPause()
                } label: {
                    Image(systemName: engine.state == .playing ? "pause.fill" : "play.fill")
                        .font(.system(size: settings.fontSize * 0.8, weight: .medium))
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                Image(systemName: "tortoise")
                    .font(.caption2)
                Slider(value: $settings.wordsPerMinute, in: 100...900, step: 25)
                Image(systemName: "hare")
                    .font(.caption2)
            }

            HStack {
                Text("\(Int(settings.wordsPerMinute)) wpm")
                Spacer()
                Text("\(Int(engine.progress * 100))%")
            }
            .font(.caption2.monospacedDigit())

            ProgressView(value: engine.progress)
                .tint(Theme(settings: settings).highlightColor)
        }
        .foregroundStyle(theme.wordColor.opacity(0.9))
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
    }
}
