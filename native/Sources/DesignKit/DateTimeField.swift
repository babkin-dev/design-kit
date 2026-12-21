import Foundation

/// A time of day typed as words: "10:36 PM", "22:36", "10:36p", "9a", "2230".
/// Plain values only, so the parsing is the same on every platform and testable.
public enum ClockTime {
    /// Hour (0–23) and minute, or nil when the words are not a time.
    public static func parse(_ text: String) -> (hour: Int, minute: Int)? {
        var words = text.lowercased().filter { !$0.isWhitespace && $0 != "." }
        var meridiem: String?
        for (suffix, value) in [("am", "am"), ("pm", "pm"), ("a", "am"), ("p", "pm")] where words.hasSuffix(suffix) {
            meridiem = value
            words.removeLast(suffix.count)
            break
        }
        let digits: [Int]
        if words.contains(":") {
            let parts = words.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]), parts[1].count == 2 else { return nil }
            digits = [hour, minute]
        } else {
            guard !words.isEmpty, words.count <= 4, words.allSatisfy(\.isNumber), let number = Int(words) else { return nil }
            digits = words.count <= 2 ? [number, 0] : [number / 100, number % 100]
        }
        var (hour, minute) = (digits[0], digits[1])
        guard (0...59).contains(minute) else { return nil }
        if let meridiem {
            guard (1...12).contains(hour) else { return nil }
            hour = hour % 12 + (meridiem == "pm" ? 12 : 0)
        }
        guard (0...23).contains(hour) else { return nil }
        return (hour, minute)
    }

    /// `day` at the typed time in `calendar`, keeping the day; nil when the words are not a time.
    public static func applying(_ text: String, to day: Date, calendar: Calendar = .current) -> Date? {
        guard let time = parse(text) else { return nil }
        return calendar.date(bySettingHour: time.hour, minute: time.minute, second: 0, of: day)
    }
}

#if os(macOS)
import SwiftUI

/// A moment as words in the text colour: the day, which opens a graphical calendar
/// beneath it, then the time as a plain field you type into ("10:36 PM", "22:36",
/// "10:36p"). ↑ and ↓ move it a minute, with ⇧ fifteen.
public struct PlainDateTimeValue: View {
    @Binding var moment: Date
    let latest: Date?
    let label: String
    private let draft: Binding<Date?>?
    private let submit: (() -> Void)?
    @State private var open = false
    @State private var text = ""
    @FocusState private var editing: Bool

    /// `latest` caps the moment (a finished entry cannot end after now).
    /// A form can read the draft as it is typed and submit after Return commits it.
    public init(_ label: String, moment: Binding<Date>, latest: Date? = nil,
                draft: Binding<Date?>? = nil, onSubmit: (() -> Void)? = nil) {
        self.label = label
        _moment = moment
        self.latest = latest
        self.draft = draft
        submit = onSubmit
    }

    public var body: some View {
        HStack(spacing: DesignTokens.Space.row) {
            Button { open = true } label: {
                Text(Self.day(moment))
                    .foregroundStyle(.primary)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label + " day, " + Self.day(moment))
            .workspacePopover(isPresented: $open, arrowEdge: .bottom) {
                DatePicker(label, selection: dayBinding, in: ...(latest ?? .distantFuture), displayedComponents: .date)
                    .datePickerStyle(.graphical).labelsHidden().padding(DesignTokens.Space.item)
            }
            ZStack(alignment: .leading) {
                // Reserves the widest time so the row never shifts while typing.
                Text(Self.time(Self.widest)).hidden()
                TextField(label + " time", text: timeInput)
                    .textFieldStyle(.plain)
                    .accessibilityLabel(label + " time")
                    .focused($editing)
                    .onSubmit {
                        if commit() { submit?() }
                    }
            }
            .monospacedDigit()
            .fixedSize()
            .onKeyPress(.upArrow, phases: .down) { press in nudge(press.modifiers.contains(.shift) ? 15 : 1) }
            .onKeyPress(.downArrow, phases: .down) { press in nudge(press.modifiers.contains(.shift) ? -15 : -1) }
            .help("Type a time, or use ↑ and ↓")
        }
        .onAppear { resetText() }
        .onChange(of: moment) { _, _ in if !editing { resetText() } }
        .onChange(of: editing) { _, focused in if !focused { _ = commit() } }
    }

    private var timeInput: Binding<String> {
        Binding(get: { text }, set: { value in
            text = value
            draft?.wrappedValue = proposedTime
        })
    }

    private var proposedTime: Date? {
        if text == Self.time(moment) { return moment }
        return ClockTime.applying(text, to: moment).map(capped)
    }

    private var dayBinding: Binding<Date> {
        Binding(get: { moment }, set: { day in
            let calendar = Calendar.current
            let time = calendar.dateComponents([.hour, .minute], from: proposedTime ?? moment)
            if let next = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: day) {
                set(next)
                resetText()
            }
            open = false
        })
    }

    private func resetText() {
        text = Self.time(moment)
        draft?.wrappedValue = moment
    }

    private func commit() -> Bool {
        let value = proposedTime
        if let value { set(value) }
        resetText()
        return value != nil
    }

    private func nudge(_ minutes: Int) -> KeyPress.Result {
        let base = ClockTime.applying(text, to: moment) ?? moment
        set(base.addingTimeInterval(TimeInterval(minutes * 60)))
        resetText()
        return .handled
    }

    private func set(_ value: Date) {
        let next = capped(value)
        if next != moment { moment = next }
    }

    private func capped(_ value: Date) -> Date { latest.map { min(value, $0) } ?? value }

    private static let widest = Calendar.current.date(bySettingHour: 22, minute: 58, second: 0, of: .now) ?? .now

    static func day(_ date: Date) -> String {
        let sameYear = Calendar.current.isDate(date, equalTo: .now, toGranularity: .year)
        return date.formatted(sameYear ? .dateTime.weekday(.abbreviated).month(.abbreviated).day()
                                       : .dateTime.month(.abbreviated).day().year())
    }

    static func time(_ date: Date) -> String { date.formatted(date: .omitted, time: .shortened) }
}
#endif
