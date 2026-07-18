import SwiftUI

/// Resolves raw `AppSettings` values (hex strings, font names) into SwiftUI types.
/// Views should pull colors and fonts from here, never hardcode them.
struct Theme {
    let settings: AppSettings

    @MainActor var highlightColor: Color { Color(hex: settings.highlightColorHex) ?? .red }
    @MainActor var wordColor: Color { Color(hex: settings.wordColorHex) ?? .white }
    @MainActor var notchBackground: Color { Color(hex: settings.notchBackgroundColorHex) ?? .black }

    @MainActor var wordFont: Font {
        if settings.fontName.isEmpty {
            return .system(size: settings.fontSize, weight: .medium, design: .default)
        }
        return .custom(settings.fontName, size: settings.fontSize)
    }
}

extension Color {
    /// Parse "#RRGGBB" or "#RRGGBBAA". Returns nil for malformed strings.
    init?(hex: String) {
        var string = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if string.hasPrefix("#") { string.removeFirst() }
        guard string.count == 6 || string.count == 8,
              let value = UInt64(string, radix: 16) else { return nil }

        let r, g, b, a: Double
        if string.count == 6 {
            r = Double((value >> 16) & 0xFF) / 255
            g = Double((value >> 8) & 0xFF) / 255
            b = Double(value & 0xFF) / 255
            a = 1
        } else {
            r = Double((value >> 24) & 0xFF) / 255
            g = Double((value >> 16) & 0xFF) / 255
            b = Double((value >> 8) & 0xFF) / 255
            a = Double(value & 0xFF) / 255
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}
