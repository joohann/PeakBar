import AppKit
import SwiftUI

/// Calls `onOpen` when the panel opens and `onClose` when it closes. The menu bar panel is the
/// key window while it shows and stops being it as soon as you click elsewhere.
struct PanelCloseObserver: NSViewRepresentable {
    var onOpen: () -> Void = {}
    let onClose: () -> Void

    func makeNSView(context: Context) -> ObserverView { ObserverView(onOpen: onOpen, onClose: onClose) }
    func updateNSView(_ view: ObserverView, context: Context) {
        view.onOpen = onOpen
        view.onClose = onClose
    }

    final class ObserverView: NSView {
        var onOpen: () -> Void
        var onClose: () -> Void
        private var token: NSObjectProtocol?
        private var openToken: NSObjectProtocol?

        init(onOpen: @escaping () -> Void, onClose: @escaping () -> Void) {
            self.onOpen = onOpen
            self.onClose = onClose
            super.init(frame: .zero)
        }

        required init?(coder: NSCoder) { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stopObserving()
            guard let window else { return }
            token = NotificationCenter.default.addObserver(
                forName: NSWindow.didResignKeyNotification, object: window, queue: .main
            ) { [weak self] _ in self?.onClose() }
            openToken = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main
            ) { [weak self] _ in self?.onOpen() }
        }

        private func stopObserving() {
            if let token { NotificationCenter.default.removeObserver(token) }
            if let openToken { NotificationCenter.default.removeObserver(openToken) }
            token = nil
            openToken = nil
        }

        deinit { stopObserving() }
    }
}
