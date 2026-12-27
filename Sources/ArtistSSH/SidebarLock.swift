import SwiftUI
import AppKit

extension View {
    /// Verhindert, dass die Seitenleiste eines NavigationSplitView zugeklappt werden kann
    /// (Ziehen der Trennlinie, Fenstergröße). Als Hintergrund in die Seitenleiste setzen.
    func sidebarCannotCollapse() -> some View {
        background(SidebarLock())
    }
}

private struct SidebarLock: NSViewRepresentable {
    func makeNSView(context: Context) -> LockView { LockView() }
    func updateNSView(_ view: LockView, context: Context) { view.scheduleApply() }

    final class LockView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            scheduleApply()
        }

        func scheduleApply() {
            DispatchQueue.main.async { [weak self] in self?.apply() }
        }

        private func apply() {
            var view: NSView? = superview
            while let current = view {
                if let split = current as? NSSplitView,
                   let controller = split.delegate as? NSSplitViewController {
                    for item in controller.splitViewItems where item.behavior == .sidebar || item === controller.splitViewItems.first {
                        if item.canCollapse { item.canCollapse = false }
                        item.canCollapseFromWindowResize = false
                    }
                    return
                }
                view = current.superview
            }
        }
    }
}
