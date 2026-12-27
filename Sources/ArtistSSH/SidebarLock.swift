import SwiftUI
import AppKit

extension View {
    /// Verhindert, dass die Seitenleiste eines NavigationSplitView zugeklappt werden kann
    /// (Ziehen der Trennlinie, Fenstergröße). Als Hintergrund in die Seitenleiste setzen.
    func sidebarCannotCollapse(minimumWidth: CGFloat) -> some View {
        background(SidebarLock(minimumWidth: minimumWidth))
    }
}

private struct SidebarLock: NSViewRepresentable {
    let minimumWidth: CGFloat

    func makeNSView(context: Context) -> LockView {
        let view = LockView()
        view.minimumWidth = minimumWidth
        return view
    }

    func updateNSView(_ view: LockView, context: Context) {
        view.minimumWidth = minimumWidth
        view.scheduleApply()
    }

    final class LockView: NSView {
        var minimumWidth: CGFloat = 0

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
                        if item.minimumThickness < minimumWidth { item.minimumThickness = minimumWidth }
                    }
                    // Eine bereits schmalere Leiste (z.B. aus gespeicherter Fenstergröße) verbreitern
                    if let sidebar = controller.splitViewItems.first,
                       sidebar.viewController.view.frame.width < minimumWidth {
                        split.setPosition(minimumWidth, ofDividerAt: 0)
                    }
                    return
                }
                view = current.superview
            }
        }
    }
}
