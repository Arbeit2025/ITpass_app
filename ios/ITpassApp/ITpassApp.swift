// ITpassApp.swift
// ITパスポート試験対策アプリ（iOSアプリ版）エントリーポイント

import SwiftUI

@main
struct ITpassApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ITpassPalette {
    let scheme: ColorScheme

    private var isDark: Bool { scheme == .dark }
    var canvas: Color { isDark ? Color(.systemBackground) : rgb(0xEAF4FF) }
    var card: Color { isDark ? Color(.secondarySystemBackground) : .white }
    var inset: Color { isDark ? Color(.tertiarySystemBackground) : rgb(0xF2F7FF) }
    var accent: Color { isDark ? rgb(0x8EC8FF) : rgb(0x1D5BA5) }
    var action: Color { isDark ? rgb(0x296BB9) : rgb(0x1D5BA5) }
    var correct: Color { isDark ? rgb(0x9AE6BD) : rgb(0x19643F) }
    var incorrect: Color { isDark ? rgb(0xFFB4B0) : rgb(0xA92D35) }
    var correctFill: Color { isDark ? rgb(0x183B2B) : rgb(0xEAF8EF) }
    var incorrectFill: Color { isDark ? rgb(0x45252A) : rgb(0xFDEEF0) }
    var bookmark: Color { isDark ? rgb(0xFFBC74) : rgb(0x864508) }

    private func rgb(_ hex: UInt32) -> Color {
        Color(.sRGB, red: Double((hex >> 16) & 255) / 255,
              green: Double((hex >> 8) & 255) / 255,
              blue: Double(hex & 255) / 255, opacity: 1)
    }
}

private struct ITpassScreenTheme: ViewModifier {
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let palette = ITpassPalette(scheme: scheme)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { palette.canvas.ignoresSafeArea() }
            .toolbarBackground(palette.canvas, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .tint(palette.accent)
    }
}

extension View {
    func itpassScreenTheme() -> some View {
        modifier(ITpassScreenTheme())
    }
}
