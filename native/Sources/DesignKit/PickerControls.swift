import SwiftUI

#if os(macOS)
/// The Mac toolbar's segmented choice for discrete options.
/// A flat toolbar item has no shared backing, and the stock segmented Picker then draws loose
/// labels with uneven gaps, so this draws its own 30 pt track with evenly padded segments.
/// VoiceOver still reads it as a picker.
public struct ToolbarSegments<Value: Hashable>: View {
    @Environment(\.kitTheme) private var theme
    let title: String
    @Binding var selection: Value
    let options: [(value: Value, title: String)]

    public init(_ title: String, selection: Binding<Value>, options: [(Value, String)]) {
        self.title = title
        _selection = selection
        self.options = options.map { (value: $0.0, title: $0.1) }
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.tight) {
            ForEach(options.indices, id: \.self) { index in
                let option = options[index], chosen = option.value == selection
                Button { selection = option.value } label: {
                    Text(option.title)
                        .fontWeight(chosen ? .medium : .regular)
                        .monospacedDigit()
                        .foregroundStyle(chosen ? theme.colors.primary ?? Color.primary : theme.colors.secondary ?? Color.secondary)
                        .trackSegment(fill: chosen ? theme.colors.selectedFill : .clear)
                }
                .buttonStyle(.plain)
            }
        }
        .toolbarTrack()
        .accessibilityRepresentation {
            Picker(title, selection: $selection) {
                ForEach(options.indices, id: \.self) { Text(options[$0].title).tag(options[$0].value) }
            }
        }
    }
}

/// ‹ Today ›: one period back, back to the current one, one forward, as a single control on the
/// same 30 pt track as `ToolbarSegments`, so a page's period controls read as one row
/// (rules/primitives/choosers.md). `isCurrent` quiets "Today" while the current period shows.
public struct PeriodStepper: View {
    let title: String
    let unit: String
    let isCurrent: Bool
    let canGoForward: Bool
    let shortcut: KeyboardShortcut?
    let previous: () -> Void
    let current: () -> Void
    let next: () -> Void

    /// `unit` names the step for help and VoiceOver ("Week": "Previous Week").
    /// `canGoForward` false stops › at the current period.
    public init(_ title: String = "Today", unit: String, isCurrent: Bool = false, canGoForward: Bool = true, shortcut: KeyboardShortcut? = nil,
                previous: @escaping () -> Void, current: @escaping () -> Void, next: @escaping () -> Void) {
        self.title = title
        self.unit = unit
        self.isCurrent = isCurrent
        self.canGoForward = canGoForward
        self.shortcut = shortcut
        self.previous = previous
        self.current = current
        self.next = next
    }

    public var body: some View {
        HStack(spacing: 0) {
            TrackButton(help: "Previous " + unit, action: previous) { Image(systemName: "chevron.left") }
                .accessibilityIdentifier("period.previous")
            TrackButton(help: title, action: current) {
                Text(title).fontWeight(.medium).foregroundStyle(isCurrent ? .secondary : .primary)
                    .padding(.horizontal, DesignTokens.Space.tight)
            }
            .keyboardShortcut(shortcut)
            .accessibilityIdentifier("period.current")
            TrackButton(help: "Next " + unit, action: next) { Image(systemName: "chevron.right") }
                .disabled(!canGoForward)
                .opacity(canGoForward ? 1 : SystemsDesign.disabledOpacity)
                .accessibilityIdentifier("period.next")
        }
        .toolbarTrack()
    }
}

/// One target inside a 30 pt track: a segment's height, a grey capsule while hovered.
private struct TrackButton<Label: View>: View {
    @Environment(\.kitTheme) private var theme
    let help: String
    let action: () -> Void
    @ViewBuilder let label: Label
    @State private var hovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            label
                .frame(minWidth: ControlMetrics.segmentHeight)
                .trackSegment(fill: hovered ? theme.colors.hoverFill : .clear)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .animation(DesignMotion.respecting(reduceMotion || !theme.animationsEnabled, DesignMotion.hover), value: hovered)
        .help(help)
        .accessibilityLabel(help)
    }
}

extension View {
    /// A text action in the Mac toolbar: the same 30 pt track as `ToolbarSegments`,
    /// its words as far from the edge as "Today" inside a `PeriodStepper`.
    public func toolbarPill() -> some View {
        ThemeReader { theme in
            self.font(theme.type.bodyFont).fontWeight(.medium)
                .padding(.horizontal, ControlMetrics.pillPadding)
                .frame(height: ControlMetrics.trackHeight)
                .background(theme.colors.trackFill, in: Capsule())
                .contentShape(Capsule())
                .padding(.horizontal, ControlMetrics.trackMargin)
        }
    }

    /// The capsule every toolbar track shares, half the control gap on each side.
    fileprivate func toolbarTrack() -> some View {
        ThemeReader { theme in
            self.font(theme.type.bodyFont)
                .padding(ControlMetrics.trackInset)
                .background(theme.colors.trackFill, in: Capsule())
                .fixedSize()
                .padding(.horizontal, ControlMetrics.trackMargin)
        }
    }

    /// One segment or step inside a track.
    fileprivate func trackSegment(fill: Color) -> some View {
        padding(.horizontal, ControlMetrics.segmentPadding)
            .frame(height: ControlMetrics.segmentHeight)
            .background(fill, in: Capsule())
            .contentShape(Capsule())
    }
}

/// A page's toolbar filter: the filter symbol alone (filled while it narrows the page), holding
/// an inline `Picker("Show", …)`. No menu arrow: the symbol already says it opens choices.
public struct FilterMenu<Content: View>: View {
    var active: Bool
    var help: String
    @ViewBuilder var content: Content
    public init(active: Bool, help: String, @ViewBuilder content: () -> Content) {
        self.active = active
        self.help = help
        self.content = content()
    }

    public var body: some View {
        Menu { content } label: {
            Label("Filter", systemImage: active ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
        }
        .menuIndicator(.hidden)
        .help(help)
    }
}

public struct DayNavigator: View {
    @Binding var day: Date
    /// `.day`, `.weekOfYear`, `.month` or `.year`.
    var unit: Calendar.Component = .day
    /// Set by a page whose weeks start on a fixed weekday, not the locale's.
    var current: Bool? = nil
    /// Whether › may move past the current day, week or month; by default only weeks and months may.
    var allowsFuture: Bool? = nil
    /// The calendar that defines a week.
    var calendar: Calendar = .current
    let shortcuts: Bool
    @State private var choosing = false
    private var byDay: Bool { unit == .day }
    private var future: Bool { allowsFuture ?? !byDay }
    private var unitName: String { byDay ? "Day" : unit == .month ? "Month" : unit == .year ? "Year" : "Week" }
    private var isCurrent: Bool { current ?? calendar.isDate(day, equalTo: .now, toGranularity: unit) }
    /// "Fri, Nov 6", "Nov 2 – 8", "November 2026" or "2026".
    private var title: String {
        switch unit {
        case .day: return NativeDateText.weekdayDay(day)
        case .month: return day.formatted(.dateTime.month(.wide).year())
        case .year: return day.formatted(.dateTime.year())
        default:
            guard let week = calendar.dateInterval(of: unit, for: day) else { return NativeDateText.weekdayDay(day) }
            let last = week.end.addingTimeInterval(-1)
            return (week.start..<last).formatted(.interval.month(.abbreviated).day())
        }
    }
    public init(day: Binding<Date>, unit: Calendar.Component = .day, current: Bool? = nil,
                allowsFuture: Bool? = nil, calendar: Calendar = .current, shortcuts: Bool = true) {
        self.shortcuts = shortcuts
        _day = day
        self.unit = unit
        self.current = current
        self.allowsFuture = allowsFuture
        self.calendar = calendar
    }

    public var body: some View {
        ControlGroup {
            Button { step(-1) } label: { Label("Previous \(unitName)", systemImage: "chevron.left") }
                .keyboardShortcut(shortcuts ? KeyboardShortcut(.leftArrow, modifiers: .command) : nil).help("Previous \(unitName.lowercased())" + (shortcuts ? " (⌘←)" : ""))
            // The date itself opens a small calendar underneath.
            Button { choosing = true } label: { Text(title).monospacedDigit() }
                .help(byDay ? "Choose a day" : "Choose a \(unitName.lowercased())")
                .accessibilityLabel("Date: " + title)
            Button { step(1) } label: { Label("Next \(unitName)", systemImage: "chevron.right") }
                .keyboardShortcut(shortcuts ? KeyboardShortcut(.rightArrow, modifiers: .command) : nil).disabled(!future && isCurrent).help("Next \(unitName.lowercased())" + (shortcuts ? " (⌘→)" : ""))
        }
        .fixedSize()
        .workspacePopover(isPresented: $choosing, arrowEdge: .bottom) {
            let selection = Binding(get: { day }, set: { day = $0; choosing = false })
            VStack(spacing: 8) {
                Group {
                    if future { DatePicker("Day", selection: selection, displayedComponents: .date) }
                    else { DatePicker("Day", selection: selection, in: ...Date.now, displayedComponents: .date) }
                }.datePickerStyle(.graphical).labelsHidden()
                Button(byDay ? "Today" : "This \(unitName)") { day = .now; choosing = false }
                    .disabled(isCurrent)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .padding(16)
            // The calendar keeps regular text when its toolbar item sets a symbol weight.
            .fontWeight(.regular)
            .imageScale(.medium)
        }
        // ⌘T works without opening the menu.
        .background {
            Button("Today") { day = .now }.keyboardShortcut(shortcuts ? KeyboardShortcut("t", modifiers: .command) : nil).disabled(isCurrent)
                .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
    }
    private func step(_ count: Int) {
        guard let next = calendar.date(byAdding: unit, value: count, to: day),
              future || (calendar.dateInterval(of: unit, for: next)?.start ?? next) <= .now else { return }
        // Never land on a future day inside the current week or month.
        day = future ? next : min(next, .now)
    }
}

/// A date shown as "Sat, Oct 3" that opens a graphical calendar; the middle of `DayNavigator`
/// and the Date row of edit sheets. Choosing a day closes the calendar.
public struct DayButton: View {
    @Binding var day: Date
    /// Days ahead are offered only where they make sense (a planned flight).
    var allowsFuture = false
    @State private var choosing = false
    public init(day: Binding<Date>, allowsFuture: Bool = false) {
        _day = day
        self.allowsFuture = allowsFuture
    }

    public var body: some View {
        Button { choosing.toggle() } label: {
            Text(NativeDateText.weekdayDay(day)).monospacedDigit().frame(minWidth: 96)
        }
        .nativeDateButtonShape(.capsule)
        .help("Choose a day")
        .workspacePopover(isPresented: $choosing, arrowEdge: .bottom) {
            let selection = Binding(get: { day }, set: { day = $0; choosing = false })
            Group {
                if allowsFuture { DatePicker("Day", selection: selection, displayedComponents: .date) }
                else { DatePicker("Day", selection: selection, in: ...Date.now, displayedComponents: .date) }
            }.datePickerStyle(.graphical).labelsHidden().padding(16)
        }
    }
}

public enum NativeDateText {
    /// "Sat, Oct 3", with the year only for another year: a record row's day, the daily log's day.
    public static func weekdayDay(_ date: Date) -> String {
        Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
            ? date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
            : date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year())
    }
}

#endif

/// Native date controls share a shape only at the individual Button boundary.
/// Never apply this style to a page or toolbar: inherited shapes also reach its
/// unrelated controls and can distort the operating system's toolbar chrome.
public extension Button {
    @MainActor func nativeDateButtonShape(_ shape: ButtonBorderShape) -> some View {
        self.buttonStyle(.bordered).buttonBorderShape(shape)
    }
}
