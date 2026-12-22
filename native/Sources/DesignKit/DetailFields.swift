#if os(macOS)
import SwiftUI

/// One field of a detail panel (a task's side panel): a fixed label column —
/// its symbol in a fixed slot, its name in the secondary colour — then the
/// value, every value starting on one shared left edge. Values are plain
/// (`PlainValueMenu`, `PlainDateValue`, text): never a tinted pop-up button,
/// capsule or bordered control.
public struct DetailFieldRow<Value: View>: View {
    @Environment(\.kitTheme) private var theme
    let name: String
    let symbol: String
    @ViewBuilder let value: Value
    public static var labelWidth: CGFloat { 132 }

    public init(_ name: String, symbol: String, @ViewBuilder value: () -> Value) {
        self.name = name; self.symbol = symbol; self.value = value()
    }

    public var body: some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: symbol).frame(width: 18, alignment: .center).accessibilityHidden(true)
                Text(name)
            }
            .foregroundStyle(theme.secondaryStyle)
            .frame(width: Self.labelWidth, alignment: .leading)
            value.frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 28)
        .accessibilityElement(children: .combine)
    }
}

/// A value chosen from a short list, drawn as its words in the text colour
/// with the up-down chevron and no button chrome; the menu holds the choices
/// (an inline `Picker` gives them their checkmarks). `symbolColor` is for a
/// colour that means something (a status, a project), never the accent.
public struct PlainValueMenu<Content: View>: View {
    let value: String
    var symbol: String?
    var symbolColor: Color?
    var quiet: Bool
    @ViewBuilder let content: Content

    public init(_ value: String, symbol: String? = nil, symbolColor: Color? = nil, quiet: Bool = false, @ViewBuilder content: () -> Content) {
        self.value = value; self.symbol = symbol; self.symbolColor = symbolColor; self.quiet = quiet; self.content = content()
    }

    public var body: some View {
        Menu { content.plainMenuSymbols() } label: {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).foregroundStyle(symbolColor ?? (quiet ? .secondary : .primary)) }
                Text(value).lineLimit(1)
                Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.tertiary)
            }
            .foregroundStyle(quiet ? .secondary : .primary)
            .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }
}

public extension View {
    /// A menu's item symbols in the text colour, as macOS draws its own menus:
    /// the window's tint would otherwise colour them.
    func plainMenuSymbols() -> some View { tint(.primary) }
}

/// A day shown as words in the text colour ("Sun, Nov 22"); a click opens a
/// graphical calendar beneath it. Plain like `PlainValueMenu`.
public struct PlainDateValue: View {
    @Binding var day: Date
    @State private var open = false

    public init(day: Binding<Date>) { _day = day }

    public var body: some View {
        Button { open = true } label: {
            HStack(spacing: 4) {
                Text(day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))
                Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.tertiary)
            }
            .foregroundStyle(.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .workspacePopover(isPresented: $open, arrowEdge: .bottom) {
            DatePicker("Day", selection: $day, displayedComponents: .date)
                .datePickerStyle(.graphical).labelsHidden().padding(16)
        }
    }
}
#endif
