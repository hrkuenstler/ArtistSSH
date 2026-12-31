import SwiftUI
import AppKit

@MainActor
final class DesignsUIState: ObservableObject {
    @Published var pendingDelete: String?
    @Published var selection: String? = TerminalDesign.standardID
}

/// Window for managing terminal designs.
struct DesignsView: View {
    @EnvironmentObject private var store: BookmarkStore
    @Environment(\.openWindow) private var openWindow
    @StateObject private var ui = DesignsUIState()

    var body: some View {
        NavigationSplitView {
            List(selection: $ui.selection) {
                Section("Built-in") {
                    ForEach(TerminalDesign.builtIns) { row($0) }
                }
                Section("Custom") {
                    if store.designs.isEmpty {
                        Text("None yet – create one with +")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(store.designs) { row($0) }
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 250, max: 420)
            .toolbar(removing: .sidebarToggle)
            .sidebarCannotCollapse(minimumWidth: 220)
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
                ContentUnavailableView("No Design Selected", systemImage: "paintpalette")
            }
        }
        .onChange(of: ui.selection) { old, _ in
            if let old { store.ensureUniqueDesignName(old) }
        }
        .onDisappear {
            if let id = ui.selection { store.ensureUniqueDesignName(id) }
        }
        .toolbar {
            ToolbarItemGroup {
                Menu {
                    Button("Copy of “\(selectedDesign.name)”") {
                        ui.selection = store.addDesign(copying: selectedDesign)
                    }
                    Divider()
                    Section("Templates") {
                        ForEach(TerminalDesign.templates) { t in
                            Button(t.name) { ui.selection = store.addDesign(copying: t, name: t.name) }
                        }
                    }
                } label: {
                    Label("New", systemImage: "plus")
                }
                .help("New Design")

                Button { deleteSelected() } label: {
                    Label("Delete", systemImage: "trash")
                }
                .disabled(selectedDesign.isBuiltIn || ui.selection == nil)
                .help("Delete custom design")

                Button { store.defaultDesignID = selectedDesign.id } label: {
                    Label("Make Default", systemImage: "star")
                }
                .disabled(ui.selection == nil || store.defaultDesignID == selectedDesign.id)
                .help("Use as the default design for all connections without their own assignment")

                Button {
                    Launcher.run(DesignPreview.sampleCommand, name: selectedDesign.name, design: selectedDesign, keepOpen: true)
                    if TerminalApp.current == .embedded { openWindow(id: "manager") }
                } label: {
                    Label("Test in Terminal", systemImage: "play.rectangle")
                }
                .disabled(ui.selection == nil)
                .help("Opens a terminal window with this design")
            }
        }
        .confirmationDialog(
            Text("Delete “\(store.designs.first { $0.id == ui.pendingDelete }?.name ?? "")”?"),
            isPresented: Binding(get: { ui.pendingDelete != nil },
                                 set: { if !$0 { ui.pendingDelete = nil } }),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let id = ui.pendingDelete { performDelete(id) }
                ui.pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { ui.pendingDelete = nil }
        } message: {
            Text("Connections using this design will switch to the default design. This cannot be undone.")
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
                    .help("Default design")
            }
            if d.isBuiltIn {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.secondary)
                    .help("Built-in, read-only")
            }
        }
        .tag(d.id)
        .contextMenu {
            Button("Duplicate") { ui.selection = store.addDesign(copying: d) }
            Button("Make Default") { store.defaultDesignID = d.id }
            if !d.isBuiltIn {
                Divider()
                Button("Delete", role: .destructive) { ui.pendingDelete = d.id }
            }
        }
    }

    /// Asks before deleting (see confirmationDialog).
    private func deleteSelected() {
        guard let id = ui.selection, !selectedDesign.isBuiltIn else { return }
        ui.pendingDelete = id
    }

    private func performDelete(_ id: String) {
        store.deleteDesign(id)
        if ui.selection == id { ui.selection = TerminalDesign.standardID }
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
                        Label("Built-in design, read-only.", systemImage: "lock.fill")
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let onDuplicate {
                            Button("Duplicate and Edit", action: onDuplicate)
                        }
                    }
                }
            }

            Section("Preview") {
                DesignPreview(design: design)
                    .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
                let n = store.usageCount(of: design.id)
                (store.defaultDesignID == design.id
                     ? Text("Default design · used by \(n) connection(s)")
                     : Text("Used by \(n) connection(s)"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Group {
                Section("Name") {
                    TextField("Name", text: $design.name)
                    if !readOnly && store.isDesignNameTaken(design.name, except: design.id) {
                        Label("This name is already in use. A number will be added.", systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }

                if !design.keepProfile {
                    Section("Colors") {
                        ColorPicker("Background", selection: colorBinding(\.background), supportsOpacity: false)
                        ColorPicker("Text", selection: colorBinding(\.text), supportsOpacity: false)
                        ColorPicker("Bold text", selection: colorBinding(\.bold), supportsOpacity: false)
                        ColorPicker("Cursor", selection: colorBinding(\.cursor), supportsOpacity: false)
                    }

                    Section("Font") {
                        HStack {
                            TextField("Font name", text: $design.fontName)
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
                                Text("Size")
                                Spacer()
                                Text("\(design.fontSize) pt").monospacedDigit()
                            }
                        }
                    }

                    Section("Window Size") {
                        Stepper(value: $design.columns, in: 20...400, step: 10) {
                            HStack { Text("Columns"); Spacer(); Text("\(design.columns)").monospacedDigit() }
                        }
                        Stepper(value: $design.rows, in: 5...200, step: 2) {
                            HStack { Text("Rows"); Spacer(); Text("\(design.rows)").monospacedDigit() }
                        }
                    }
                }

                Section {
                    TextField("Base profile", text: $design.baseProfile, prompt: Text("optional, e.g. Pro"))
                } header: {
                    Text("Terminal Profile")
                } footer: {
                    Text("Applied first; the settings above override it.")
                }
            }
            .disabled(readOnly)
        }
        .formStyle(.grouped)
        .hardTopEdge()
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

/// Mock terminal window with the design's colors and font.
struct DesignPreview: View {
    let design: TerminalDesign

    static let sampleCommand = "printf '\\033[1mArtistSSH\\033[0m – design test\\n'; ls -la ~ | head -5"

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
                (design.keepProfile ? Text("Profile settings") : Text(verbatim: "\(design.columns) × \(design.rows)"))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(8)
            .background(.bar)

            if design.keepProfile {
                Text("The terminal profile is left unchanged.")
                    .padding(12)
                    .frame(maxWidth: .infinity, minHeight: 110, alignment: .topLeading)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "Last login: Mon Jan  5 09:41:00 on ttys001").foregroundStyle(fg)
                    Text(verbatim: "Linux server 6.12.0 aarch64").foregroundStyle(fg)
                    Text("Important: bold text").bold().foregroundStyle(bold)
                    HStack(spacing: 0) {
                        Text(verbatim: "user@server:~ $ ").foregroundStyle(fg)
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
