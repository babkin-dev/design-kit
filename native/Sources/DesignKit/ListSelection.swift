#if os(macOS)
import AppKit
import SwiftUI

public extension View {
    /// The list still owns selection and keyboard navigation. The row draws its neutral fill.
    func neutralListRow(selected: Bool) -> some View {
        ThemeReader { theme in
            self.background { ListSelectionAnchor() }
                .listRowBackground(
                    RoundedRectangle(cornerRadius: theme.metrics.controlRadius)
                        .fill(selected ? theme.colors.selectedFill : .clear)
                )
        }
    }
}

private struct ListSelectionAnchor: NSViewRepresentable {
    func makeNSView(context: Context) -> Anchor { Anchor() }
    func updateNSView(_ view: Anchor, context: Context) { view.apply() }

    final class Anchor: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            apply()
        }

        func apply() {
            guard window != nil else { return }
            // A row can move during a SwiftUI update. Look for its table after that update.
            Task { @MainActor [weak self] in
                guard let self,
                      let table = sequence(first: self as NSView, next: { $0.superview })
                        .lazy.compactMap({ $0 as? NSTableView }).first,
                      table.selectionHighlightStyle != .none else { return }
                table.selectionHighlightStyle = .none
            }
        }

        override func hitTest(_ point: NSPoint) -> NSView? { nil }
    }
}
#endif
