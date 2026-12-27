import SwiftUI
import AppKit

@MainActor
final class DesignsUIState: ObservableObject {
    @Published var selection: String? = TerminalDesign.standardID
}

/// Fenster zum Verwalten der Terminal-Designs.
struct DesignsView: View {
    @EnvironmentObject private var store: BookmarkStore
    @StateObject private var ui = DesignsUIState()

    var body: some View {
        NavigationSplitView {
            List(selection: $ui.selection) {
                Section("Mitgeliefert") {
                    ForEach(TerminalDesign.builtIns) { row($0) }
                }
                Section("Eigene") {
                    if store.designs.isEmpty {
                        Text("Noch keine – mit + anlegen")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.designs) { row($0) }
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 250)
            .onDeleteCommand { deleteSelected() }
        } detail: {
            if let id = ui.selection {
                if let binding = store.designBinding(for: id) {
                    DesignEditor(design: binding, readOnly: false)
                        .id(id)
                } else if let builtIn = TerminalDesign.builtIns.first(where: { $0.id == id }) {
                    DesignEditor(design: .constant(builtIn), readOnly: true) {
                        ui.selection = store.addDesign(copying: builtIn)
                    }
                    .id(id)
                }
            } else {
                ContentUnavailableView("Kein Design ausgewählt", systemImage: "paintpalette")
            }
        }
        .toolbar {
            ToolbarItemGroup {
                Menu {
                    Button("Kopie von „\(selectedDesign.name)“") {
                        ui.selection = store.addDesign(copying: selectedDesign)
                    }
                    Divider()
                    Section("Vorlagen") {
                        ForEach(TerminalDesign.templates) { t in
                            Button(t.name) { ui.selection = store.addDesign(copying: t, name: t.name) }
                        }
                    }
                } label: {
                    Label("Neu", systemImage: "plus")
                }
                .help("Neues Design")

                Button { deleteSelected() } label: {
                    Label("Löschen", systemImage: "trash")
                }
                .disabled(selectedDesign.isBuiltIn || ui.selection == nil)
                .help("Eigenes Design löschen")

                Button { store.defaultDesignID = selectedDesign.id } label: {
                    Label("Als Standard", systemImage: "star")
                }
                .disabled(ui.selection == nil || store.defaultDesignID == selectedDesign.id)
                .help("Als Standard-Design für alle Verbindungen ohne eigene Zuordnung festlegen")

                Button {
                    Launcher.run(DesignPreview.sampleCommand, appearance: selectedDesign.appearance(title: selectedDesign.name))
                } label: {
                    Label("Im Terminal testen", systemImage: "play.rectangle")
                }
                .disabled(ui.selection == nil)
                .help("Öffnet ein Terminalfenster mit diesem Design")
            }
        }
    }

    private var selectedDesign: TerminalDesign {
        store.allDesigns.first { $0.id == ui.selection } ?? store.defaultDesign
    }

    private func row(_ d: TerminalDesign) -> some View {
        HStack(spacing: 8) {
            ThemeSwatch(background: hexValue(d.background), text: hexValue(d.text))
            Text(d.name)
            Spacer()
            if store.defaultDesignID == d.id {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                    .help("Standard-Design")
            }
            if d.isBuiltIn {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                    .help("Mitgeliefert, schreibgeschützt")
            }
        }
        .tag(d.id)
        .contextMenu {
            Button("Duplizieren") { ui.selection = store.addDesign(copying: d) }
            Button("Als Standard festlegen") { store.defaultDesignID = d.id }
            if !d.isBuiltIn {
                Divider()
                Button("Löschen", role: .destructive) {
                    store.deleteDesign(d.id)
                    if ui.selection == d.id { ui.selection = TerminalDesign.standardID }
                }
            }
        }
    }

    private func deleteSelected() {
        guard let id = ui.selection, !selectedDesign.isBuiltIn else { return }
        store.deleteDesign(id)
        ui.selection = TerminalDesign.standardID
    }
}

struct DesignEditor: View {
    @Binding var design: TerminalDesign
    let readOnly: Bool
    var onDuplicate: (() -> Void)? = nil
    @EnvironmentObject private var store: BookmarkStore

    var body: some View {
        Form {
            if readOnly {
                Section {
                    HStack {
                        Label("Mitgeliefertes Design, schreibgeschützt.", systemImage: "lock.fill")
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let onDuplicate {
                            Button("Duplizieren und bearbeiten", action: onDuplicate)
                        }
                    }
                }
            }

            Section("Vorschau") {
                DesignPreview(design: design)
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                let n = store.usageCount(of: design.id)
                Text(store.defaultDesignID == design.id
                     ? "Standard-Design · von \(n) Verbindung(en) verwendet"
                     : "Von \(n) Verbindung(en) verwendet")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Group {
                Section("Name") {
                    TextField("Name", text: $design.name)
                }

                if !design.keepProfile {
                    Section("Farben") {
                        ColorPicker("Hintergrund", selection: colorBinding(\.background), supportsOpacity: false)
                        ColorPicker("Text", selection: colorBinding(\.text), supportsOpacity: false)
                        ColorPicker("Fette Schrift", selection: colorBinding(\.bold), supportsOpacity: false)
                        ColorPicker("Cursor", selection: colorBinding(\.cursor), supportsOpacity: false)
                    }

                    Section("Schrift") {
                        HStack {
                            TextField("Schriftart", text: $design.fontName)
                            Menu {
                                ForEach(Self.monospacedFonts, id: \.self) { f in
                                    Button(f) { design.fontName = f }
                                }
                            } label: { Image(systemName: "chevron.down") }
                            .menuStyle(.borderlessButton)
                            .fixedSize()
                        }
                        Stepper(value: $design.fontSize, in: 6...48) {
                            HStack {
                                Text("Größe")
                                Spacer()
                                Text("\(design.fontSize) pt").monospacedDigit()
                            }
                        }
                    }

                    Section("Fenstergröße") {
                        Stepper(value: $design.columns, in: 20...400, step: 10) {
                            HStack { Text("Spalten"); Spacer(); Text("\(design.columns)").monospacedDigit() }
                        }
                        Stepper(value: $design.rows, in: 5...200, step: 2) {
                            HStack { Text("Zeilen"); Spacer(); Text("\(design.rows)").monospacedDigit() }
                        }
                    }
                }

                Section {
                    TextField("Basis-Profil", text: $design.baseProfile, prompt: Text("optional, z.B. Pro"))
                } header: {
                    Text("Terminal-Profil")
                } footer: {
                    Text("Wird zuerst angewendet, die Einstellungen oben überschreiben es.")
                }
            }
            .disabled(readOnly)
        }
        .formStyle(.grouped)
    }

    private func colorBinding(_ key: WritableKeyPath<TerminalDesign, String>) -> Binding<Color> {
        Binding(
            get: { ThemeSwatch.color(hexValue(design[keyPath: key])) },
            set: { newColor in
                guard let c = NSColor(newColor).usingColorSpace(.sRGB) else { return }
                let r = UInt32((c.redComponent * 255).rounded())
                let g = UInt32((c.greenComponent * 255).rounded())
                let b = UInt32((c.blueComponent * 255).rounded())
                design[keyPath: key] = hexString(r << 16 | g << 8 | b)
            }
        )
    }

    static let monospacedFonts: [String] = {
        let names = NSFontManager.shared.availableFontNames(with: .fixedPitchFontMask) ?? []
        return names.filter { !$0.hasPrefix(".") }.sorted()
    }()
}

/// Nachgebildetes Terminalfenster mit den Farben und der Schrift des Designs.
struct DesignPreview: View {
    let design: TerminalDesign

    static let sampleCommand = "printf '\\033[1mArtistSSH\\033[0m – Design-Test\\n'; ls -la ~ | head -5"

    var body: some View {
        let bg = ThemeSwatch.color(hexValue(design.background))
        let fg = ThemeSwatch.color(hexValue(design.text))
        let bold = ThemeSwatch.color(hexValue(design.bold))
        let cursor = ThemeSwatch.color(hexValue(design.cursor))
        let font = Font.custom(design.fontName, size: CGFloat(design.fontSize))

        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Circle().fill(Color(red: 1, green: 0.37, blue: 0.34)).frame(width: 10, height: 10)
                Circle().fill(Color(red: 1, green: 0.74, blue: 0.18)).frame(width: 10, height: 10)
                Circle().fill(Color(red: 0.16, green: 0.78, blue: 0.25)).frame(width: 10, height: 10)
                Spacer()
                Text(design.keepProfile ? "Profil-Einstellungen" : "\(design.columns) × \(design.rows)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(8)
            .background(.bar)

            if design.keepProfile {
                Text("Das Terminal-Profil wird nicht verändert.")
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last login: Sun Dec 27 11:42:24 on ttys004").foregroundStyle(fg)
                    Text("Linux raspberrypi5 6.12 aarch64").foregroundStyle(fg)
                    Text("Wichtig: fette Schrift").bold().foregroundStyle(bold)
                    HStack(spacing: 0) {
                        Text("user@host:~ $ ").foregroundStyle(fg)
                        Rectangle().fill(cursor).frame(width: CGFloat(design.fontSize) * 0.6,
                                                       height: CGFloat(design.fontSize) * 1.15)
                    }
                }
                .font(font)
                .padding(12)
                .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
                .background(bg)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.separator))
    }
}
