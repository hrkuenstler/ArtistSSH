import SwiftUI

extension View {
    /// Hervorgehobener blauer Toolbar-Knopf. Unter macOS 26 ignoriert die Toolbar die Farbe von
    /// .borderedProminent, daher dort der Glas-Stil.
    @ViewBuilder
    func prominentBlueButton() -> some View {
        if #available(macOS 26.0, *) {
            buttonStyle(.glassProminent).tint(.blue)
        } else {
            buttonStyle(.borderedProminent).tint(.blue)
        }
    }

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
