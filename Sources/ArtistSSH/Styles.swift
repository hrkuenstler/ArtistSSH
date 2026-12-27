import SwiftUI

extension View {
    /// Klare Trennlinie unter der Toolbar über scrollbarem Inhalt. macOS 26 zeichnet dort sonst
    /// keine Linie (auch .hard zeigt sie nur beim Scrollen), daher eine feste Trennlinie.
    @ViewBuilder
    func hardTopEdge() -> some View {
        if #available(macOS 26.0, *) {
            scrollEdgeEffectStyle(.hard, for: .top)
                .safeAreaInset(edge: .top, spacing: 0) { Divider() }
        } else {
            self
        }
    }
}

/// Blau gefüllter Kapsel-Knopf mit weißer Schrift; deaktiviert grau.
struct FilledCapsuleButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(isEnabled ? Color.white : Color.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(isEnabled
                    ? Color.blue.opacity(configuration.isPressed ? 0.75 : 1)
                    : Color.secondary.opacity(0.15))
            )
            .contentShape(Capsule())
    }
}
