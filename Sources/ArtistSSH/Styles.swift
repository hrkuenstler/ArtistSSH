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

