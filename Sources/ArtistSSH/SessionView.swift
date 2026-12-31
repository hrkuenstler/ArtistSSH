import SwiftUI
import SwiftTerm

/// Bar above the terminal: state, title, switch between terminal and settings.
struct SessionBar: View {
    let session: SSHSession
    let connect: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            SessionDot(isRunning: session.isRunning)
            Text(verbatim: session.title)
                .lineLimit(1)
                .truncationMode(.middle)
            if !session.isRunning {
                Text("Connection closed")
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if let log = session.log {
                Button { NSWorkspace.shared.activateFileViewerSelecting([log.url]) } label: {
                    Image(systemName: "doc.text")
                }
                .buttonStyle(.borderless)
                .help(Text(verbatim: log.url.lastPathComponent))
                .accessibilityLabel(Text("Show Logs"))
            }
            if !session.isRunning {
                Button("Connect", action: connect)
                Button("Close") { SessionManager.shared.close(session.id) }
            }
            if session.hasBookmark {
                Picker("Settings", selection: Binding(get: { session.showsSettings },
                                                      set: {
                                                          session.wantsFocus = !$0
                                                          session.showsSettings = $0
                                                      })) {
                    Text(verbatim: "Terminal").tag(false)
                    Text("Settings").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }
}

struct SessionDot: View {
    let isRunning: Bool

    var body: some View {
        Circle()
            .fill(isRunning ? SwiftUI.Color.green : .secondary)
            .frame(width: 8, height: 8)
    }
}

/// Shows the terminal view owned by the session.
struct TerminalPane: NSViewRepresentable {
    let session: SSHSession
    /// Current design, so changes in the Designs window apply immediately.
    let design: TerminalDesign?

    func makeNSView(context: Context) -> ContainerView {
        ContainerView(session: session)
    }

    func updateNSView(_ view: ContainerView, context: Context) {
        if let design, design != view.design {
            view.design = design
            session.apply(design)
        }
        view.layer?.backgroundColor = session.view.nativeBackgroundColor.cgColor
        view.focusIfWanted()
    }

    final class ContainerView: NSView {
        private let session: SSHSession
        var design: TerminalDesign?
        private static let inset: CGFloat = 6

        init(session: SSHSession) {
            self.session = session
            super.init(frame: .zero)
            wantsLayer = true
            layer?.masksToBounds = true
            addSubview(session.view)
        }

        required init?(coder: NSCoder) { fatalError("not used") }

        override func layout() {
            super.layout()
            // Ignore intermediate sizes while the view is being inserted
            guard session.view.superview === self, bounds.width > 100, bounds.height > 60 else { return }
            let frame = bounds.insetBy(dx: Self.inset, dy: Self.inset)
            if session.view.frame != frame { session.view.frame = frame }
            session.startIfNeeded()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            focusIfWanted()
        }

        func focusIfWanted() {
            guard session.wantsFocus, window != nil else { return }
            DispatchQueue.main.async { [weak self] in
                guard let self, self.session.wantsFocus, let window = self.window,
                      self.session.view.window === window else { return }
                if window.makeFirstResponder(self.session.view) { self.session.wantsFocus = false }
            }
        }
    }
}
