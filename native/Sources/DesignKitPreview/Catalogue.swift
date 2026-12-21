#if os(macOS)
import DesignKit
import SwiftUI

enum CatalogueSection: String, CaseIterable, Identifiable {
    case playground, typography, colour, buttons, menus, cards, activity, tasks, records, settings, states, sheets, sidebar, devices, agents
    var id: Self { self }

    var title: String {
        switch self {
        case .playground: "Playground"
        case .typography: "Typography"
        case .colour: "Colour"
        case .buttons: "Buttons and switches"
        case .menus: "Menus and dropdowns"
        case .cards: "Cards and figures"
        case .activity: "Body activity"
        case .tasks: "Tasks"
        case .records: "Records and feed"
        case .settings: "Settings"
        case .states: "Empty, loading and error"
        case .sheets: "Sheets"
        case .sidebar: "Sidebar"
        case .devices: "Devices"
        case .agents: "AI agents"
        }
    }

    var symbol: String {
        switch self {
        case .playground: "slider.horizontal.3"
        case .typography: "textformat"
        case .colour: "paintpalette"
        case .buttons: "button.horizontal"
        case .menus: "filemenu.and.selection"
        case .cards: "rectangle.grid.2x2"
        case .activity: "heart.text.square"
        case .tasks: "checklist"
        case .records: "list.bullet.rectangle"
        case .settings: "gearshape"
        case .states: "tray"
        case .sheets: "rectangle.on.rectangle"
        case .sidebar: "sidebar.left"
        case .devices: "desktopcomputer"
        case .agents: "sparkles"
        }
    }

    var summary: String {
        switch self {
        case .playground: "Change one control to compare the same interaction across four themes."
        case .typography: "One scale: hierarchy by size, weight and three text colours."
        case .colour: "Every colour from tokens.json, resolved for this appearance."
        case .buttons: "One filled neutral action, quiet everything else; switches are the only blue control."
        case .menus: "Plain values with the up-down chevron, menus in the text colour, a filter symbol alone."
        case .cards: "Figures lead, one card one question, charts in series colours."
        case .activity: "Body → Activity: figures, last night, vitals beside their usual, trends in family colours."
        case .tasks: "A compact table: status symbol, title, quiet marks, caption columns, full-width lines."
        case .records: "Dated tables under headings and the wide feed row."
        case .settings: "A pane of groups in faint wells: words left, one control right."
        case .states: "One look for nothing to show, and status as a word with its symbol."
        case .sheets: "Title, scrolling form, opaque footer with its problem line."
        case .sidebar: "Rows, compact groups, the update card and the app's foot."
        case .devices: "Fixed-width device cards from plain values; missing is never zero."
        case .agents: "One card per AI account, each limit a meter in the agent's colour."
        }
    }
}

/// A section's page: its name, what it shows, then its specimens. No scroll view, so it can be
/// measured whole for a capture.
struct CataloguePage: View {
    let section: CatalogueSection
    var adjustments = Adjustments()

    var body: some View {
        VStack(alignment: .leading, spacing: SystemsDesign.sectionGap) {
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
                Text(section.title).font(SystemsDesign.pageTitleFont)
                Text(section.summary).font(SystemsDesign.captionFont).foregroundStyle(.secondary)
            }
            content
        }
        .padding(SystemsDesign.pageInset)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private var content: some View {
        switch section {
        case .playground: Playground(options: adjustments)
        case .typography: TypographySpecimens()
        case .colour: ColourSpecimens()
        case .buttons: ButtonSpecimens()
        case .menus: MenuSpecimens()
        case .cards: CardSpecimens()
        case .activity: ActivitySpecimens()
        case .tasks: TaskSpecimens()
        case .records: RecordSpecimens()
        case .settings: SettingsSpecimens()
        case .states: StateSpecimens()
        case .sheets: SheetSpecimens()
        case .sidebar: SidebarSpecimens()
        case .devices: DeviceCards(devices: Sample.devices) { _ in }
        case .agents: AgentUsageCards(accounts: Sample.agents, empty: "No agents report yet.", artwork: { _ in nil }) { _ in }
        }
    }
}

/// A labelled specimen: a small uppercase name over the real component.
struct Specimen<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    init(_ title: String, @ViewBuilder content: () -> Content) { self.title = title; self.content = content() }
    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.row) {
            EyebrowText(title)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Typography and colour

private struct TypographySpecimens: View {
    private let fonts: [(String, Font, String)] = [
        ("Page title · 26 bold", SystemsDesign.pageTitleFont, "Tasks"),
        ("Pane title · 20 semibold", SystemsDesign.paneTitleFont, "General"),
        ("Sheet title · 15 semibold", SystemsDesign.titleFont, "New task"),
        ("Card title · 13 semibold", SystemsDesign.cardTitleFont, "Last night"),
        ("Row title · 13 medium", SystemsDesign.rowTitleFont, "Review the onboarding copy"),
        ("Body · 13", SystemsDesign.bodyFont, "Readings beside your 30-day average."),
        ("Caption · 12", SystemsDesign.captionFont, "Updated 2 min ago"),
        ("Figure label · 12 medium", SystemsDesign.figureLabelFont, "Recovery"),
        ("Figure · 28 light", SystemsDesign.figureFont, "2,343"),
        ("Meter · 15", SystemsDesign.meterFont, "36%"),
    ]

    var body: some View {
        CardSection(title: "Type scale", fills: false) {
            ForEach(fonts, id: \.0) { name, font, sample in
                HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Space.item) {
                    Text(name).font(SystemsDesign.captionFont).foregroundStyle(.secondary).frame(width: 200, alignment: .leading)
                    Text(sample).font(font)
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Space.item) {
                Text("Eyebrow · 10 mono").font(SystemsDesign.captionFont).foregroundStyle(.secondary).frame(width: 200, alignment: .leading)
                EyebrowText("Column heading")
            }
        }
        CardSection(title: "Three text colours", fills: false) {
            HStack(spacing: SystemsDesign.sectionGap) {
                Text("Primary: words and numbers").foregroundStyle(.primary)
                Text("Secondary: supporting words").foregroundStyle(.secondary)
                Text("Tertiary: chevrons and placeholders").foregroundStyle(.tertiary)
            }
            .font(SystemsDesign.bodyFont)
        }
    }
}

private struct ColourSpecimens: View {
    typealias Pair = (light: UInt32, dark: UInt32)
    private let groups: [(String, [(String, Pair)])] = [
        ("Surfaces, darkest first", [("Chrome", DesignTokens.Colour.surfaceChrome), ("Page", DesignTokens.Colour.surfacePage),
                                    ("Card", DesignTokens.Colour.surfaceCard), ("Raised", DesignTokens.Colour.surfaceRaised)]),
        ("Fills and lines", [("Well", DesignTokens.Colour.fillWell), ("Hover", DesignTokens.Colour.fillHover),
                             ("Selected", DesignTokens.Colour.fillSelected), ("Empty", DesignTokens.Colour.fillEmpty),
                             ("Hairline", DesignTokens.Colour.lineHairline), ("Strong", DesignTokens.Colour.lineStrong)]),
        ("Actions", [("Neutral action", DesignTokens.Colour.accentNeutral), ("Accent: switches, links", DesignTokens.Colour.accentApps)]),
        ("Status (with a word)", [("OK", DesignTokens.Colour.statusOk), ("Warning", DesignTokens.Colour.statusWarning), ("Failed", DesignTokens.Colour.statusFailed)]),
        ("Chart series", zip(["Slate", "Sage", "Sand", "Plum", "Steel", "Clay"], DesignTokens.Colour.series).map { ($0, $1) }),
        ("Body families", [("Sleep", DesignTokens.Colour.bodySleep), ("Recovery", DesignTokens.Colour.bodyRecovery), ("Heart", DesignTokens.Colour.bodyHeart)]),
        ("Agents", [("Claude", DesignTokens.Colour.agentClaude), ("Codex", DesignTokens.Colour.agentCodex), ("Gemini", DesignTokens.Colour.agentGemini)]),
    ]

    var body: some View {
        ForEach(groups, id: \.0) { title, swatches in
            Specimen(title) {
                HStack(spacing: DesignTokens.Space.item) {
                    ForEach(swatches, id: \.0) { name, pair in Swatch(name: name, colour: DesignColour.adaptive(pair)) }
                }
            }
        }
    }
}

private struct Swatch: View {
    let name: String
    let colour: Color
    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
            RoundedRectangle(cornerRadius: SystemsDesign.controlRadius, style: .continuous).fill(colour)
                .overlay { RoundedRectangle(cornerRadius: SystemsDesign.controlRadius, style: .continuous).strokeBorder(SystemsDesign.cardOutline) }
                .frame(width: 96, height: 44)
            Text(name).font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(width: 96, alignment: .leading)
    }
}

// MARK: Buttons and menus

private struct ButtonSpecimens: View {
    @State private var on = true
    @State private var off = false
    @State private var done = true
    @State private var open = false
    @State private var range = "30d"

    var body: some View {
        SystemsCardGrid(minimumWidth: 360, maximumColumns: 2) {
            CardSection(title: "Actions") {
                HStack(spacing: DesignTokens.Space.row) {
                    Button("Cancel") {}.buttonStyle(.quietAction)
                    Button("Save") {}.buttonStyle(.prominentAction)
                }
                HStack(spacing: DesignTokens.Space.row) {
                    Button("Delete") {}.buttonStyle(QuietButtonStyle(.destructive, large: true))
                    Button("Save") {}.buttonStyle(.prominentAction).disabled(true)
                    Text("disabled").font(SystemsDesign.captionFont).foregroundStyle(.tertiary)
                }
                HStack(spacing: DesignTokens.Space.row) {
                    Button("Join Call") {}.buttonStyle(.prominentAction).neutralProminentActions(false)
                    Text("Accent only where a window opts in").font(SystemsDesign.captionFont).foregroundStyle(.secondary)
                }
            }
            CardSection(title: "Quiet", detail: "In a card's title row") {
                Button("Show All") {}
            } content: {
                HStack(spacing: DesignTokens.Space.row) {
                    Button("Reconnect") {}.buttonStyle(.quiet)
                    Button("Edit…") {}.buttonStyle(.quiet)
                    FeedRowAction("Mark as Read", symbol: "checkmark") {}
                    FeedRowAction("Clear", symbol: "xmark") {}
                }
                Text("Borderless until hovered; a fill on hover, a firmer one while pressed.")
                    .font(SystemsDesign.captionFont).foregroundStyle(.secondary)
            }
            CardSection(title: "Switches and checkboxes") {
                HStack {
                    Text("Sync automatically")
                    Spacer()
                    Toggle("Sync automatically", isOn: $on).toggleStyle(.accentSwitch).labelsHidden()
                }
                HStack {
                    Text("Show completed")
                    Spacer()
                    Toggle("Show completed", isOn: $off).toggleStyle(.accentSwitch).labelsHidden()
                }
                HStack(spacing: DesignTokens.Space.row) {
                    Toggle("Done", isOn: $done).toggleStyle(CircleCheckboxStyle()).labelsHidden()
                    Text("A task's circle")
                    Spacer()
                    Toggle("Include weekends", isOn: $off)
                }
            }
            CardSection(title: "Toolbar controls") {
                ToolbarSegments("Range", selection: $range, options: [("7d", "Week"), ("30d", "Month"), ("1y", "Year")])
                PeriodStepper(unit: "Week", isCurrent: true, previous: {}, current: {}, next: {})
                Text("Today").toolbarPill()
            }
        }
    }
}

private struct MenuSpecimens: View {
    @State private var project = "Website"
    @State private var status = "In Progress"
    @State private var day = Date()
    @State private var sort = "Due date"
    @State private var filter = "All"
    @State private var stock = "Weekly"

    var body: some View {
        SystemsCardGrid(minimumWidth: 360, maximumColumns: 2) {
            CardSection(title: "Detail fields") {
                DetailFieldRow("Project", symbol: "folder") {
                    PlainValueMenu(project, symbol: "circle.fill", symbolColor: SystemsDesign.series(0)) {
                        Picker("Project", selection: $project) {
                            ForEach(["Website", "Studio", "Operations"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.inline).labelsHidden()
                    }
                }
                DetailFieldRow("Status", symbol: "circle.dashed") {
                    PlainValueMenu(status) {
                        Picker("Status", selection: $status) {
                            ForEach(["To Do", "In Progress", "Done"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.inline).labelsHidden()
                    }
                }
                DetailFieldRow("Due", symbol: "calendar") { PlainDateValue(day: $day) }
                DetailFieldRow("Owner", symbol: "person") {
                    PlainValueMenu("Unassigned", quiet: true) { Button("Assign to Me") {} }
                }
            }
            CardSection(title: "Page menus") {
                HStack(spacing: DesignTokens.Space.item) {
                    FilterMenu(active: filter != "All", help: "Filter tasks") {
                        Picker("Show", selection: $filter) {
                            ForEach(["All", "Mine", "Overdue"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.inline)
                    }
                    .fixedSize()
                    PlainValueMenu("Sort: " + sort, quiet: true) {
                        Picker("Sort", selection: $sort) {
                            ForEach(["Due date", "Priority", "Title"], id: \.self) { Text($0).tag($0) }
                        }.pickerStyle(.inline).labelsHidden()
                    }
                    WorkspaceRows.actions("Website") {
                        Button("Rename…") {}
                        Button("Archive") {}
                        Divider()
                        Button("Delete…", role: .destructive) {}
                    }
                }
                HStack {
                    Text("Repeat")
                    Spacer()
                    Picker("Repeat", selection: $stock) {
                        ForEach(["Daily", "Weekly", "Monthly"], id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden().fixedSize()
                }
                Text("A stock pop-up takes the neutral tint; its choices keep their checkmarks.")
                    .font(SystemsDesign.captionFont).foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: Cards, activity, tasks, records

private struct CardSpecimens: View {
    var body: some View {
        FactStrip(facts: [
            .init(title: "Sessions", value: "14", note: "3 more than last month"),
            .init(title: "Total time", value: "11 h 20 min", note: "48 min a session"),
            .init(title: "Distance", value: "84.6 km", note: "Runs, rides and swims"),
            .init(title: "Average strain", value: "12.4 / 21"),
        ])
        SystemsCardGrid(minimumWidth: 360, maximumColumns: 2) {
            CardSection(title: "Steps", detail: "Last 14 days") {
                DotBars(values: Sample.steps, labels: [0: "Start", 13: "Today"], height: SystemsDesign.chartHeight)
            }
            CardSection(title: "By type") {
                BarList(items: [
                    .init(label: "Running", symbol: "figure.run", value: 6, display: "6"),
                    .init(label: "Strength", symbol: "dumbbell", value: 4, display: "4"),
                    .init(label: "Cycling", symbol: "figure.outdoor.cycle", value: 3, display: "3"),
                    .init(label: "Swimming", symbol: "figure.pool.swim", value: 1, display: "1"),
                ])
            }
            CardSection(title: "Storage", detail: "420 of 1,000 GB") {
                LevelBar(fraction: 0.42)
                HStack(spacing: DesignTokens.Space.row) {
                    Text("CPU").font(SystemsDesign.figureLabelFont).foregroundStyle(.secondary)
                    Sparkline(values: [12, 18, 22, 15, nil, 19, 24, 18, 30, 26], range: 0...100)
                    Text("18%").font(SystemsDesign.meterFont)
                    WarningMark("Memory pressure is high")
                }
            }
            CardSection(title: "Status words") {
                StatusLabel("Healthy", systemImage: "checkmark.circle.fill", tone: .success)
                StatusLabel("Runs out before it resets", systemImage: "exclamationmark.triangle.fill", tone: .warning)
                StatusLabel(problem: "Couldn’t reach the server")
                StatusLabel("Paused", systemImage: "pause.circle", tone: .neutral)
            }
        }
    }
}

private struct ActivitySpecimens: View {
    private let stages: [(String, Double, Color)] = [
        ("Deep", 92, SystemsDesign.BodyColour.sleep), ("REM", 104, SystemsDesign.BodyColour.sleep.opacity(0.65)),
        ("Light", 216, SystemsDesign.BodyColour.sleep.opacity(0.32)), ("Awake", 28, SystemsDesign.emptyFill),
    ]

    var body: some View {
        FactStrip(facts: [
            .init(title: "Recovery", value: "84%", note: "usual 72", status: .init("Green", systemImage: "circle.fill", tone: .success)),
            .init(title: "Sleep", value: "7 h 20 min", note: "In bed 7 h 48 min"),
            .init(title: "Strain", value: "11.8", note: "usual 10.9"),
            .init(title: "Steps", value: "7,200", note: "Sample data"),
        ])
        SystemsCardGrid(minimumWidth: 320, maximumColumns: 2, spacing: SystemsDesign.sectionGap) {
            CardSection(title: "Last night", detail: "In bed 7 h 48 min") {
                let total = stages.reduce(0) { $0 + $1.1 }
                ProportionBar(shares: stages.map(\.1), colors: stages.map(\.2))
                ForEach(stages, id: \.0) { name, minutes, colour in
                    ShareRow(name, color: colour, value: "\(Int(minutes) / 60) h \(Int(minutes) % 60) min",
                             share: (minutes / total).formatted(.percent.precision(.fractionLength(0))))
                }
            }
            CardSection(title: "Vitals", detail: "Beside your 30-day average") {
                BaselineRow("Heart-rate variability", symbol: "waveform.path.ecg", tint: SystemsDesign.BodyColour.heart, value: "61 ms", baseline: "usual 54")
                BaselineRow("Resting heart rate", symbol: "heart", tint: SystemsDesign.BodyColour.heart, value: "52 bpm", baseline: "usual 54")
                BaselineRow("Breathing rate", symbol: "lungs", value: "14.2 /min", baseline: "usual 14.6")
                BaselineRow("Blood oxygen", symbol: "drop", value: "97%", baseline: "usual 97")
                BaselineRow("Skin temperature", symbol: "thermometer.medium", value: "—")
            }
            trend("Recovery", Sample.recovery, 0...100, SystemsDesign.BodyColour.recovery, "80%")
            trend("Heart-rate variability", Sample.heartVariability, 30...70, SystemsDesign.BodyColour.heart, "61 ms")
        }
    }

    private func trend(_ title: String, _ values: [Double?], _ range: ClosedRange<Double>, _ tint: Color, _ figure: String) -> some View {
        CardSection(title: title, detail: figure) {
            Sparkline(values: values, range: range, tint: tint, height: SystemsDesign.chartHeight / 2)
            HStack {
                Text("Start"); Spacer(); Text("Today")
            }
            .font(SystemsDesign.captionFont).foregroundStyle(.secondary)
        }
    }
}

private struct TaskSpecimens: View {
    @State private var groups = Sample.tasks

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: DesignTokens.Space.row) {
                EyebrowText("Name").padding(.leading, DesignTokens.Space.item + DesignTokens.Space.row)
                Spacer()
                EyebrowText("Project").frame(width: TaskSampleRow.projectWidth, alignment: .leading)
                EyebrowText("Due").frame(width: TaskSampleRow.dueWidth, alignment: .leading)
                EyebrowText("Status").frame(width: TaskSampleRow.statusWidth, alignment: .leading)
            }
            .padding(.horizontal, DesignTokens.Space.row)
            .padding(.bottom, DesignTokens.Space.row)
            SystemsHairline()
            ForEach(groups.indices, id: \.self) { group in
                HStack(spacing: DesignTokens.Space.row) {
                    Text(groups[group].0).font(SystemsDesign.rowTitleFont)
                    Text("\(groups[group].1.count)").font(SystemsDesign.captionFont).foregroundStyle(.secondary)
                }
                .padding(.top, DesignTokens.Space.item).padding(.bottom, DesignTokens.Space.tight).padding(.horizontal, DesignTokens.Space.row)
                ForEach(groups[group].1.indices, id: \.self) { index in
                    if index > 0 { SystemsHairline() }
                    TaskSampleRow(task: $groups[group].1[index])
                }
            }
        }
        .padding(SystemsDesign.cardPadding)
        .systemsCard()
        Text("Kit pieces only: StatusTone symbols, PlainValueMenu, EyebrowText, SystemsHairline and the hover fill. The host supplies each row.")
            .font(SystemsDesign.captionFont).foregroundStyle(.secondary)
    }
}

/// A compact task row drawn from kit pieces: 13 pt text, 3 pt above and below, caption columns.
private struct TaskSampleRow: View {
    static let projectWidth: CGFloat = 120, dueWidth: CGFloat = 72, statusWidth: CGFloat = 112
    @Binding var task: Sample.TaskItem
    @State private var hovered = false

    var body: some View {
        HStack(spacing: DesignTokens.Space.row) {
            Menu {
                Picker("Status", selection: $task.state) {
                    ForEach(Sample.TaskItem.State.allCases, id: \.self) { Label($0.title, systemImage: $0.symbol).tag($0) }
                }.pickerStyle(.inline).plainMenuSymbols()
            } label: {
                Image(systemName: task.state.symbol).foregroundStyle(task.state.tone.color)
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .padding(.leading, CGFloat(task.depth) * DesignTokens.Workspace.symbolWidth)
            Text(task.title).lineLimit(1).strikethrough(task.state == .done)
                .foregroundStyle(task.state == .done ? .secondary : .primary).layoutPriority(1)
            HStack(spacing: DesignTokens.Space.row) {
                if let subtasks = task.subtasks { Label("\(subtasks.done)/\(subtasks.total)", systemImage: "checklist").labelStyle(CompactLabelStyle()) }
                if task.notes { Image(systemName: "text.alignleft") }
            }
            .font(SystemsDesign.captionFont).foregroundStyle(.tertiary)
            Spacer(minLength: DesignTokens.Space.item)
            Label { Text(task.project) } icon: { Image(systemName: "circle.fill").foregroundStyle(SystemsDesign.series(task.projectColour)).imageScale(.small) }
                .labelStyle(CompactLabelStyle()).font(SystemsDesign.captionFont).foregroundStyle(.secondary)
                .frame(width: Self.projectWidth, alignment: .leading)
            Text(task.due ?? "").font(SystemsDesign.captionFont).foregroundStyle(.secondary).frame(width: Self.dueWidth, alignment: .leading)
            Label { Text(task.state.title).lineLimit(1) } icon: { Image(systemName: task.state.symbol).foregroundStyle(task.state.tone.color) }
                .labelStyle(CompactLabelStyle()).font(SystemsDesign.captionFont).foregroundStyle(.secondary)
                .frame(width: Self.statusWidth, alignment: .leading)
        }
        .font(SystemsDesign.bodyFont)
        .padding(.vertical, 3) // design-lint: allow — compact task row
        .padding(.horizontal, DesignTokens.Space.row)
        .frame(minHeight: DesignTokens.Workspace.compactRowHeight)
        .background(hovered ? SystemsDesign.hoverFill : .clear, in: .rect(cornerRadius: SystemsDesign.controlRadius))
        .contentShape(Rectangle())
        .onHover { hovered = $0 }
    }
}

private struct RecordSpecimens: View {
    var body: some View {
        CardSection(title: "Sessions", fills: false) {
            RecordList(groups: [RecordGroup(id: .distantPast, title: "", items: Sample.sessions)],
                       columns: ("Activity", [("Distance", 90), ("Time", 90)]), dated: true) { session in
                RecordRow(icon: session.symbol, title: session.title, date: Sample.shortDay(session.date)) {
                    Text(session.distance).monospacedDigit().frame(width: 90, alignment: .trailing)
                    Text(session.time).monospacedDigit().frame(width: 90, alignment: .trailing)
                }
            }
        }
        CardSection(title: "Measurements", fills: false) {
            RecordList(groups: [RecordGroup(id: .distantPast, title: "", items: Array(Sample.sessions.prefix(2)))]) { session in
                RecordRow(icon: "scalemass", title: "Sample weight", caption: Sample.shortDay(session.date), chevron: true) {
                    Text("70.0 kg").monospacedDigit()
                }
            }
        }
        Specimen("Feed") {
            VStack(alignment: .leading, spacing: DesignTokens.Space.row) {
                FeedHeading("Today")
                FeedRow(symbol: "calendar", title: "Design review moved to 3 PM", time: "11:20 AM", caption: "Calendar", unread: true) {
                    FeedRowAction("Mark as Read", symbol: "checkmark") {}
                }
                FeedRow(symbol: "checklist", title: "Book the workshop room", time: "9:05 AM", caption: "Assigned to you")
                FeedRow(symbol: "envelope", title: "Weekly summary sent", time: "8:00 AM", dimmed: true)
            }
        }
    }
}

// MARK: Settings, states, sheets

private struct SettingsSpecimens: View {
    @State private var automatic = true
    @State private var beta = false
    @State private var interval = "Hourly"
    @State private var ready: String?

    var body: some View {
        SettingsPage(title: "General", subtitle: "Version 2.4") {
            // The preview offers a sample release without contacting a server.
            WorkspaceUpdateSettings(app: "Design Kit", automatic: $automatic, enabled: true,
                                    status: ready == nil ? "Last checked 5 minutes ago" : "Downloaded in the background",
                                    canCheck: true, check: { ready = "2.5" }, ready: ready, install: { ready = nil })
            SettingsGroup(title: "Sync", footer: "A stock pop-up keeps the neutral tint; the switch is the one blue control.") {
                SettingsRow("Include shared calendars") {
                    Toggle("Include shared calendars", isOn: $beta).labelsHidden()
                }
                SettingsRow("Refresh") {
                    Picker("Refresh", selection: $interval) {
                        ForEach(["Hourly", "Daily", "Weekly"], id: \.self) { Text($0).tag($0) }
                    }.labelsHidden().fixedSize()
                }
            }
            SettingsGroup(title: "Account") {
                SettingsRow("Signed in as", value: "sample@example.com")
                SettingsRow("Server", detail: "Reachable · 12 ms") { Button("Reconnect") {} }
            }
        }
        .frame(height: 460)
        .background(SystemsDesign.raisedBackground, in: .rect(cornerRadius: SystemsDesign.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: SystemsDesign.cardRadius).strokeBorder(SystemsDesign.cardOutline))
        SystemsCardGrid(minimumWidth: 360, maximumColumns: 2) {
            WorkspaceRows.section("Connections", symbol: "link", count: 2) {
                WorkspaceRows.switchRow(symbol: "calendar", title: "Calendar", caption: "Reads your events", isOn: $automatic, disabled: false, help: "Calendar access")
                WorkspaceRows.divider
                WorkspaceRows.row(symbol: "envelope", title: "Mail", caption: "Needs to sign in again", attention: true) {
                    Button("Reconnect") {}
                }
            }
        }
    }
}

private struct StateSpecimens: View {
    var body: some View {
        SystemsCardGrid(minimumWidth: 280, maximumColumns: 3) {
            PageStatus(kind: .loading, title: "Loading tasks…").systemsCard()
            PageStatus(kind: .empty, title: "No tasks", detail: "Tasks from connected calendars appear here.", symbol: "checklist",
                       actionTitle: "New Task", action: {}).systemsCard()
            PageStatus(kind: .failed, title: "Couldn’t load tasks", detail: "The server didn’t answer.", retry: {}).systemsCard()
        }
        Specimen("Inline notice") {
            HStack(spacing: DesignTokens.Space.item) {
                StatusLabel(problem: "Showing data from 2 hours ago", tone: .warning)
                Button("Retry") {}.buttonStyle(.quiet)
            }
        }
    }
}

private struct SheetSpecimens: View {
    @State private var title = "Review the onboarding copy"
    @State private var notes = ""
    @State private var priority = "Normal"
    @State private var remind = true
    @State private var presented = false

    var body: some View {
        HStack(alignment: .top, spacing: SystemsDesign.sectionGap) {
            sheet(problem: nil)
            sheet(problem: "The title is already used by another task.")
        }
        Button("Present as a Sheet") { presented = true }
            .buttonStyle(.quietAction)
            .workspaceSheet(isPresented: $presented) { sheet(problem: nil, close: { presented = false }) }
    }

    private func sheet(problem: String?, close: @escaping () -> Void = {}) -> some View {
        EditorSheet("New task", confirmation: "Add Task", canConfirm: !title.isEmpty, height: 380, problem: problem,
                    cancel: close, confirm: close) {
            TextField("Title", text: $title)
            TextField("Notes", text: $notes, prompt: Text("Optional"), axis: .vertical)
            Picker("Priority", selection: $priority) {
                ForEach(["Low", "Normal", "High"], id: \.self) { Text($0).tag($0) }
            }
            Toggle("Remind me", isOn: $remind).toggleStyle(.accentSwitch)
        }
        .clipShape(.rect(cornerRadius: SystemsDesign.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: SystemsDesign.cardRadius).strokeBorder(SystemsDesign.cardOutline))
    }
}

// MARK: Sidebar

private struct SidebarSpecimens: View {
    @State private var selected = "Tasks"
    @State private var open = true

    var body: some View {
        HStack(alignment: .top, spacing: SystemsDesign.sectionGap) {
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
                ForEach([("Inbox", "tray", 3), ("Today", "sun.max", nil), ("Tasks", "checklist", 12), ("Body", "heart", nil)], id: \.0) { title, symbol, count in
                    WorkspaceRow(title: title, symbol: symbol, count: count, selected: selected == title) { selected = title }
                }
                WorkspaceRow(title: "Projects", symbol: "folder", count: nil, selected: false, disclosure: open) { open.toggle() }
                if open {
                    WorkspaceRow(title: "Website", symbol: "circle.fill", color: SystemsDesign.series(0), count: 5, selected: false, compact: true) {}
                        .padding(.leading, DesignTokens.Space.item)
                    WorkspaceRow(title: "Studio", symbol: "circle.fill", color: SystemsDesign.series(2), count: 2, selected: false, compact: true) {}
                        .padding(.leading, DesignTokens.Space.item)
                }
                Spacer(minLength: DesignTokens.Space.item)
                WorkspaceAppFooter(name: "Design Kit", version: "Preview", open: {}, whatsNew: {}) {
                    WorkspaceUpdateRow(app: "Design Kit", version: "2.5", install: {})
                }
            }
            .padding(DesignTokens.Space.row)
            .frame(width: SystemsDesign.sidebarWidth, height: 420)
            .background(SystemsDesign.chromeBackground, in: .rect(cornerRadius: SystemsDesign.cardRadius))

            VStack(alignment: .leading, spacing: DesignTokens.Space.item) {
                EyebrowText("Update card")
                ForEach(Array(updateStates.enumerated()), id: \.offset) { _, state in
                    SidebarUpdateCard(appName: "Design Kit", version: "2.5.0", state: state)
                }
            }
            .frame(width: SystemsDesign.sidebarWidth)
        }
    }

    private var updateStates: [SidebarUpdateCard.State] {
        [.offered(version: "2.5.0", notes: "Faster sync.", detail: "Ready to install", canInstall: true, install: {}, skip: {}),
         .downloading(0.42, cancel: {}),
         .failed("The download was interrupted.", retry: {}, dismiss: {})]
    }
}
#endif
