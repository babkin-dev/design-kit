import Foundation
import SwiftUI

// AI agent usage in a compact dashboard: one card per account with its
// session and week limits, and one page per agent. Each app turns its own reports
// into these plain values; how they are summed and drawn lives only here.

/// One limit window of an AI account: how much of it is used and when it resets.
public struct AgentLimit: Identifiable, Equatable, Sendable {
    /// "short", "weekly" or "sonnet", as the service names the window.
    public let id: String
    public let title: String
    /// Percent left, 0–100.
    public let remaining: Double
    public let reset: Date
    public let checked: Date
    /// The service’s verdict that the window runs out before it resets; never projected here.
    public let runsOut: Date?

    public init(id: String, provider: String, remaining: Double, reset: Date, checked: Date, runsOut: Date? = nil) {
        self.id = id
        self.title = Self.name(id, provider: provider)
        self.remaining = remaining
        self.reset = reset
        self.checked = checked
        self.runsOut = runsOut
    }

    public var used: Double { min(max(100 - remaining, 0), 100) }

    /// A window's name: Gemini's short window is its daily one.
    public static func name(_ id: String, provider: String) -> String {
        switch id {
        case "weekly": "Week"
        case "sonnet": "Sonnet"
        default: provider == "gemini" ? "Day" : "Session"
        }
    }

    /// The warning's words, for the triangle's tooltip; nil when there is nothing to warn about.
    public func warning(now: Date = .now) -> String? {
        guard let runsOut, reset > now else { return nil }
        let resets = "resets " + AgentUsageText.moment(reset, now: now)
        if remaining <= 0 { return "Used up · " + resets }
        return "At this pace it runs out " + AgentUsageText.moment(runsOut, now: now) + " · " + resets
    }
}

/// One AI account and the Macs that report it.
public struct AgentAccount: Identifiable, Equatable, Sendable {
    /// "claude.work": the provider, a dot, the account.
    public let id: String
    public let provider: String
    public let title: String
    public let devices: [String]
    public let checked: Date?
    public let limits: [AgentLimit]
    /// The account's own lifetime count across every device, when the provider tells it.
    public let accountTokens: Double?

    public init(id: String, title: String, devices: [String], checked: Date?, limits: [AgentLimit], accountTokens: Double? = nil) {
        self.id = id
        self.provider = String(id.prefix { $0 != "." })
        self.title = title
        self.devices = devices
        self.checked = checked
        self.limits = limits
        self.accountTokens = accountTokens
    }

    /// The windows still open, session first.
    public func open(at now: Date) -> [AgentLimit] {
        let order = ["short", "weekly", "sonnet"]
        return limits.filter { $0.reset > now }.sorted { (order.firstIndex(of: $0.id) ?? 9) < (order.firstIndex(of: $1.id) ?? 9) }
    }

    /// What a card shows: the session and the week.
    public func card(at now: Date) -> [AgentLimit] { open(at: now).filter { $0.id == "short" || $0.id == "weekly" } }
}

public struct AgentUsageModel: Equatable, Sendable {
    public let name: String
    public let tokens: Double?
    public let cost: Double?

    public init(name: String, tokens: Double?, cost: Double?) {
        self.name = name; self.tokens = tokens; self.cost = cost
    }
}

/// One hour of one Mac's usage of one agent: the hour's start and what it cost. A figure the
/// Mac did not record is nil, never zero.
public struct AgentUsageHour: Equatable, Sendable {
    public let start: Date
    public let tokens: Double?
    public let cost: Double?

    public init(start: Date, tokens: Double?, cost: Double?) {
        self.start = start; self.tokens = tokens; self.cost = cost
    }
}

/// One day of one Mac's usage of one agent, across every login. A figure the Mac did not
/// record is nil, never zero. `hours` is that day by the hour, where the Mac reports it.
public struct AgentUsageDay: Equatable, Sendable {
    /// yyyy-MM-dd in the Mac's own calendar.
    public let date: String
    public var tokens, input, output, cacheRead, cacheWrite, reasoning, requests: Double?
    public var cost, savings: Double?
    public var models: [AgentUsageModel]
    public var hours: [AgentUsageHour]

    public init(date: String, tokens: Double? = nil, input: Double? = nil, output: Double? = nil, cacheRead: Double? = nil,
                cacheWrite: Double? = nil, reasoning: Double? = nil, requests: Double? = nil, cost: Double? = nil,
                savings: Double? = nil, models: [AgentUsageModel] = [], hours: [AgentUsageHour] = []) {
        self.date = date; self.tokens = tokens; self.input = input; self.output = output; self.cacheRead = cacheRead
        self.cacheWrite = cacheWrite; self.reasoning = reasoning; self.requests = requests; self.cost = cost
        self.savings = savings; self.models = models; self.hours = hours
    }
}

/// One Mac's daily history of one agent.
public struct AgentUsageHistory: Identifiable, Equatable, Sendable {
    public let id: String
    public let device: String
    public let days: [AgentUsageDay]

    public init(id: String, device: String, days: [AgentUsageDay]) {
        self.id = id; self.device = device; self.days = days
    }
}

/// The ranges an agent page offers: Today by the hour, then days, then everything recorded.
public enum AgentUsagePeriod: String, CaseIterable, Sendable {
    case today = "Today", week = "7 days", month = "30 days", all = "All"

    /// Days back from today, today included; nil for everything recorded.
    public func days(now: Date, calendar: Calendar = .current) -> Int? {
        switch self {
        case .today: 1
        case .week: 7
        case .month: 30
        case .all: nil
        }
    }
}

public enum AgentUsageRules {
    public static let providers = ["codex", "claude", "gemini"]

    public static func providerName(_ provider: String) -> String {
        switch provider {
        case "claude": "Claude Code"
        case "codex": "Codex"
        default: provider.capitalized
        }
    }

    /// Automatically assigned account IDs stay hidden unless the user supplies an alias.
    public static func accountTitle(provider: String, account: String, alias: String?) -> String {
        let name = providerName(provider)
        if let alias, !alias.isEmpty { return name + " · " + alias }
        let automatic = account.hasPrefix("acct-") && account.count == 21 && account.suffix(16).allSatisfy(\.isHexDigit)
        return automatic || account.isEmpty ? name : name + " · " + account
    }

    /// The provider a page key names: an account id ("claude.work") or a provider ("claude").
    public static func provider(key: String) -> String { String(key.prefix { $0 != "." }) }

    /// The accounts a page shows: the one it names, or every account of the provider it names.
    public static func accounts(_ all: [AgentAccount], key: String) -> [AgentAccount] {
        all.filter { $0.id == key || $0.provider == key }
    }

    /// The agent a model belongs to, for its mark: Claude families to Claude, GPT and other
    /// OpenAI families to Codex, Gemini to Gemini; nil for a model none names.
    public static func provider(model: String) -> String? {
        let name = model.lowercased()
        let base = name.split(separator: "/").last.map(String.init) ?? name
        if name.hasPrefix("anthropic/") || base.contains("claude") { return "claude" }
        if name.hasPrefix("google/") || base.contains("gemini") { return "gemini" }
        if name.hasPrefix("openai/") || base.hasPrefix("gpt") || base.contains("codex")
            || base.range(of: #"^o[1-9](\b|-|$)"#, options: .regularExpression) != nil { return "codex" }
        return nil
    }

    static func dayFormat(_ calendar: Calendar) -> DateFormatter {
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.calendar = Calendar(identifier: .gregorian)
        format.timeZone = calendar.timeZone
        format.dateFormat = "yyyy-MM-dd"
        return format
    }

    /// Every Mac's days in the period, one row per date, oldest first.
    public static func rows(_ histories: [AgentUsageHistory], period: AgentUsagePeriod, now: Date = .now,
                            calendar: Calendar = .current) -> [AgentUsageDay] {
        let format = dayFormat(calendar)
        let start = period.days(now: now, calendar: calendar).map {
            format.string(from: calendar.date(byAdding: .day, value: 1 - $0, to: now) ?? now)
        } ?? ""
        let end = format.string(from: now)
        let days = histories.flatMap(\.days).filter { $0.date >= start && $0.date <= end }
        let dated = Dictionary(grouping: days, by: \.date)
        return dated.keys.sorted().map { merged(dated[$0] ?? []) }
    }

    /// Several rows as one: each figure adds up; a figure no row has stays nil.
    public static func merged(_ rows: [AgentUsageDay]) -> AgentUsageDay {
        func sum(_ field: KeyPath<AgentUsageDay, Double?>) -> Double? {
            let values = rows.compactMap { $0[keyPath: field] }
            return values.isEmpty ? nil : values.reduce(0, +)
        }
        let models = Dictionary(grouping: rows.flatMap(\.models), by: \.name).map { name, items in
            let tokens = items.compactMap(\.tokens), costs = items.compactMap(\.cost)
            return AgentUsageModel(name: name, tokens: tokens.isEmpty ? nil : tokens.reduce(0, +),
                                   cost: costs.isEmpty ? nil : costs.reduce(0, +))
        }
        .sorted { ($0.cost ?? -1, $0.tokens ?? 0) > ($1.cost ?? -1, $1.tokens ?? 0) }
        return AgentUsageDay(date: rows.first?.date ?? "", tokens: sum(\.tokens), input: sum(\.input), output: sum(\.output),
                             cacheRead: sum(\.cacheRead), cacheWrite: sum(\.cacheWrite), reasoning: sum(\.reasoning),
                             requests: sum(\.requests), cost: sum(\.cost), savings: sum(\.savings), models: models,
                             hours: rows.flatMap(\.hours))
    }
}

/// A chart's columns over a period: Today by the hour, days up to a month, then weeks, then
/// months, so a long range still reads. A column with no records is zero, so quiet times show
/// as gaps. Today falls back to one day's column when no Mac reports hours.
public struct AgentUsageBuckets: Equatable, Sendable {
    public enum Unit: Sendable { case hour, day, week, month }
    public let values: [Double]
    public let unit: Unit
    public let first: String
    public let last: String
    /// Words under chosen columns, by column index.
    public let labels: [Int: String]

    public init(_ rows: [AgentUsageDay], period: AgentUsagePeriod, value: (AgentUsageDay) -> Double?,
                hourValue: ((AgentUsageHour) -> Double?)? = nil, now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        let hours = rows.flatMap(\.hours)
        if period == .today, let hourValue, !hours.isEmpty {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86400)
            var columns: [Date] = []
            var cursor = today
            while cursor < tomorrow, columns.count < 25 {
                columns.append(cursor)
                cursor = calendar.date(byAdding: .hour, value: 1, to: cursor) ?? tomorrow
            }
            var totals: [Date: Double] = [:]
            for hour in hours where hour.start >= today && hour.start < tomorrow {
                guard let amount = hourValue(hour) else { continue }
                totals[calendar.dateInterval(of: .hour, for: hour.start)?.start ?? hour.start, default: 0] += amount
            }
            unit = .hour
            values = columns.map { totals[$0] ?? 0 }
            let style = Date.FormatStyle.dateTime.hour()
            first = columns.first.map { $0.formatted(style) } ?? ""
            last = columns.last.map { $0.formatted(style) } ?? ""
            // Every sixth hour is named, so the day reads as its night, morning, noon and evening.
            labels = Dictionary(uniqueKeysWithValues: columns.enumerated()
                .filter { calendar.component(.hour, from: $0.element) % 6 == 0 }
                .map { ($0.offset, $0.element.formatted(style)) })
            return
        }
        let format = AgentUsageRules.dayFormat(calendar)
        let earliest = rows.first.flatMap { format.date(from: $0.date) }.map { calendar.startOfDay(for: $0) } ?? today
        let span = period.days(now: now, calendar: calendar)
            ?? (calendar.dateComponents([.day], from: earliest, to: today).day ?? 0) + 1
        unit = span <= 31 ? .day : span <= 180 ? .week : .month
        let component: Calendar.Component = unit == .day ? .day : unit == .week ? .weekOfYear : .month
        let start = calendar.date(byAdding: .day, value: 1 - max(span, 1), to: today) ?? today
        func bucket(_ date: Date) -> Date { calendar.dateInterval(of: component, for: date)?.start ?? date }
        var columns: [Date] = []
        var cursor = bucket(start)
        while cursor <= today, columns.count < 400 {
            columns.append(cursor)
            cursor = calendar.date(byAdding: component, value: 1, to: cursor) ?? today.addingTimeInterval(86400)
        }
        var totals: [Date: Double] = [:]
        for row in rows {
            guard let date = format.date(from: row.date), let amount = value(row) else { continue }
            totals[bucket(calendar.startOfDay(for: date)), default: 0] += amount
        }
        values = columns.map { totals[$0] ?? 0 }
        let style: Date.FormatStyle = unit == .month ? .dateTime.month(.abbreviated).year(.twoDigits) : .dateTime.month(.abbreviated).day()
        first = columns.first.map { $0.formatted(style) } ?? ""
        last = unit == .day && columns.count > 1 ? "Today" : columns.last.map { $0.formatted(style) } ?? ""
        // A single column carries only its own words: the first and last are the same column.
        labels = values.count > 1 ? [0: first, values.count - 1: last] : values.isEmpty ? [:] : [0: first]
    }
}

/// The words both apps use for an agent's times and amounts.
public enum AgentUsageText {
    private static func part(_ template: String, _ date: Date, _ calendar: Calendar) -> String {
        let format = DateFormatter()
        format.calendar = calendar
        format.timeZone = calendar.timeZone
        format.locale = .autoupdatingCurrent
        format.setLocalizedDateFormatFromTemplate(template)
        return format.string(from: date)
    }

    /// A moment with its date: "Dec 20, 9:00 PM".
    public static func moment(_ date: Date, now: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> String {
        part(calendar.isDate(date, equalTo: now, toGranularity: .year) ? "MMMd" : "yMMMd", date, calendar) + ", " + part("jmm", date, calendar)
    }

    /// A coming moment in few words: the time today, the weekday and time within the week, else the day.
    public static func soon(_ date: Date, now: Date = .now, calendar: Calendar = .autoupdatingCurrent) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return part("jmm", date, calendar) }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: date)).day ?? 0
        if (1...6).contains(days) { return part("EEE", date, calendar) + " " + part("jmm", date, calendar) }
        return part(calendar.isDate(date, equalTo: now, toGranularity: .year) ? "MMMd" : "yMMMd", date, calendar)
    }

    /// A report's age: "just now", "5 min ago", "3 hr ago", "2 days ago".
    public static func age(_ date: Date, now: Date = .now) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(date)))
        if seconds < 60 { return "just now" }
        if seconds < 3600 { return "\(seconds / 60) min ago" }
        if seconds < 86400 { return "\(seconds / 3600) hr ago" }
        let days = seconds / 86400
        return days == 1 ? "1 day ago" : "\(days) days ago"
    }

    public static func tokens(_ value: Double?) -> String {
        value.map { $0.formatted(.number.notation(.compactName).precision(.significantDigits(1...3))) } ?? "–"
    }

    public static func money(_ value: Double?) -> String {
        value.map { $0.formatted(.currency(code: "USD").presentation(.narrow)) } ?? "–"
    }
}

public extension SystemsDesign {
    /// An agent's own colour (`color.agent` tokens), for its limits, charts and badges.
    static func agentTint(_ provider: String) -> Color {
        switch provider {
        case "claude": DesignColour.adaptive(DesignTokens.Colour.agentClaude)
        case "codex": DesignColour.adaptive(DesignTokens.Colour.agentCodex)
        case "gemini": DesignColour.adaptive(DesignTokens.Colour.agentGemini)
        default: chart
        }
    }
}

#if os(macOS)

/// An agent's mark: the app's own artwork in its original colours on the neutral tile, or
/// bare beside a model's name. The kit cannot ship the apps' artwork, so each app hands it
/// over for a provider; an agent with none gets a neutral symbol, never someone else's art.
public struct AgentMark: View {
    let provider: String
    let size: CGFloat
    let tile: Bool
    let artwork: Image?

    /// `artwork` is drawn in its own colours; give it `.renderingMode(.original)` where it has them.
    public init(provider: String, size: CGFloat = DesignTokens.Size.symbolTile, tile: Bool = true, artwork: Image?) {
        self.provider = provider; self.size = size; self.tile = tile; self.artwork = artwork
    }

    public var body: some View {
        let art = Group {
            if let artwork { artwork.resizable().interpolation(.high).scaledToFit() } else {
                Image(systemName: provider == "gemini" ? "sparkle" : "sparkles").resizable().scaledToFit().foregroundStyle(.secondary)
            }
        }
        Group {
            if tile {
                let shape = RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                shape.fill(SystemsDesign.hoverFill)
                    .overlay { shape.strokeBorder(SystemsDesign.cardOutline, lineWidth: 1) }
                    .overlay { art.padding(size * 0.2) }
                    .frame(width: size, height: size)
            } else {
                art.frame(width: size, height: size)
            }
        }
        .accessibilityHidden(true)
    }
}

/// A limit's name and the share used (with its triangle when the service warns), a thin bar in the
/// agent's colour, and when it resets: always three lines, so every meter is one height.
public struct AgentMeter: View {
    let limit: AgentLimit
    let reset: String
    let tint: Color
    let now: Date

    public init(_ limit: AgentLimit, reset: String, tint: Color, now: Date) {
        self.limit = limit; self.reset = reset; self.tint = tint; self.now = now
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.row) {
            HStack(alignment: .firstTextBaseline, spacing: DesignTokens.Space.tight) {
                Text(limit.title).font(SystemsDesign.figureLabelFont).foregroundStyle(.secondary)
                Spacer(minLength: 0)
                if let warning = limit.warning(now: now) { WarningMark(warning) }
                Text(limit.used.formatted(.number.precision(.fractionLength(0))) + "%").font(SystemsDesign.meterFont)
                Text("used").font(SystemsDesign.captionFont).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            LevelBar(fraction: limit.used / 100, tint: tint, height: DesignTokens.Space.tight)
            Text(reset).font(SystemsDesign.captionFont.monospacedDigit()).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .help("Resets " + AgentUsageText.moment(limit.reset, now: now) + " · checked " + AgentUsageText.moment(limit.checked, now: now))
        .accessibilityElement(children: .combine)
    }
}

/// One card per AI account: its mark and name, which Macs report it, and its session and
/// week limits side by side. Every card is one height whatever it holds; a click opens the
/// agent's page.
public struct AgentUsageCards: View {
    let accounts: [AgentAccount]
    let empty: String
    let cardWidth: CGFloat
    let artwork: (String) -> Image?
    let open: (AgentAccount) -> Void

    /// `cardWidth` is fixed: a window resize changes how many cards fit a row, never a card.
    /// `artwork` is the app's own image of an agent's mark, nil when it ships none.
    public init(accounts: [AgentAccount], empty: String, cardWidth: CGFloat = 340,
                artwork: @escaping (String) -> Image?, open: @escaping (AgentAccount) -> Void) {
        self.accounts = accounts; self.empty = empty; self.cardWidth = cardWidth; self.artwork = artwork; self.open = open
    }

    public var body: some View {
        if accounts.isEmpty {
            CardSection(title: "AI agents", fills: false) {
                Text(empty).font(SystemsDesign.bodyFont).foregroundStyle(.secondary)
            }
        } else {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                LazyVGrid(columns: [GridItem(.adaptive(minimum: cardWidth, maximum: cardWidth), spacing: SystemsDesign.cardGap, alignment: .top)],
                          alignment: .leading, spacing: SystemsDesign.cardGap) {
                    ForEach(accounts) { account in
                        AgentUsageCard(account: account, now: context.date,
                                       mark: AgentMark(provider: account.provider, artwork: artwork(account.provider))) {
                            open(account)
                        }
                    }
                }
            }
        }
    }
}

private struct AgentUsageCard: View {
    let account: AgentAccount
    let now: Date
    let mark: AgentMark
    let open: () -> Void

    var body: some View {
        Button(action: open) { contents }
            .buttonStyle(.plain)
            .accessibilityHint("Show usage for " + account.title)
    }

    private var contents: some View {
        let limits = account.card(at: now)
        let tint = SystemsDesign.agentTint(account.provider)
        return VStack(alignment: .leading, spacing: SystemsDesign.itemGap) {
            HStack(spacing: DesignTokens.Space.row + DesignTokens.Space.tight) {
                mark
                VStack(alignment: .leading, spacing: DesignTokens.Space.hairline) {
                    Text(account.title).font(SystemsDesign.cardTitleFont).lineLimit(1)
                    Text(caption).font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(SystemsDesign.captionFont).foregroundStyle(.secondary)
            }
            // One row of meters whatever the account has: a card with one window, two or none
            // keeps the same height.
            HStack(alignment: .top, spacing: SystemsDesign.pageInset) {
                if limits.isEmpty {
                    AgentMeter(AgentLimit(id: "short", provider: account.provider, remaining: 100, reset: now, checked: now),
                               reset: "Resets", tint: tint, now: now)
                        .hidden()
                        .overlay(alignment: .leading) {
                            Text("No current limits").font(SystemsDesign.bodyFont).foregroundStyle(.secondary)
                        }
                } else {
                    ForEach(limits) { AgentMeter($0, reset: "Resets " + AgentUsageText.soon($0.reset, now: now), tint: tint, now: now) }
                }
            }
        }
        .padding(SystemsDesign.cardPadding)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .systemsCard(interactive: true)
        .accessibilityElement(children: .contain)
    }

    private var caption: String {
        let checked = account.checked.map { "Checked " + AgentUsageText.age($0, now: now) }
        return (account.devices + [checked].compactMap { $0 }).joined(separator: " · ")
    }
}

/// An agent's page: its accounts' limits, then what every Mac used in the chosen period:
/// cost and tokens, cost and tokens per day, the models and each Mac's share. The period
/// control is the page's only control, beside the agent's name.
public struct AgentUsageDetail: View {
    let key: String
    let accounts: [AgentAccount]
    let histories: [AgentUsageHistory]
    @Binding var period: AgentUsagePeriod
    let noHistory: String
    let artwork: (String) -> Image?

    /// `key` names an account ("claude.work") or a whole agent ("claude"); `noHistory` says
    /// what to turn on when no Mac reports this agent's history.
    public init(key: String, accounts: [AgentAccount], histories: [AgentUsageHistory], period: Binding<AgentUsagePeriod>,
                noHistory: String, artwork: @escaping (String) -> Image?) {
        self.key = key
        self.accounts = AgentUsageRules.accounts(accounts, key: key)
        self.histories = AgentUsageRules.provider(key: key) == "gemini" ? [] : histories
        _period = period
        self.noHistory = noHistory
        self.artwork = artwork
    }

    private var provider: String { AgentUsageRules.provider(key: key) }
    private var tint: Color { SystemsDesign.agentTint(provider) }

    public var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let rows = AgentUsageRules.rows(histories, period: period, now: context.date)
            VStack(alignment: .leading, spacing: SystemsDesign.itemGap) {
                heading.padding(.bottom, DesignTokens.Space.row)
                if !histories.isEmpty {
                    FactStrip(facts: [
                        .init(title: "Cost", value: AgentUsageText.money(rows.sum(\.cost))),
                        .init(title: "Tokens", value: AgentUsageText.tokens(rows.sum(\.tokens))),
                        .init(title: "Requests", value: AgentUsageText.tokens(rows.sum(\.requests))),
                        .init(title: "Cache savings", value: AgentUsageText.money(rows.sum(\.savings)))
                    ])
                }
                if !accounts.isEmpty {
                    SystemsCardGrid(minimumWidth: 320) {
                        ForEach(accounts) { limits($0, now: context.date) }
                    }
                }
                if histories.isEmpty {
                    if provider != "gemini" {
                        CardSection(title: "Usage", fills: false) {
                            Text(noHistory).font(SystemsDesign.bodyFont).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    SystemsCardGrid(minimumWidth: 320) {
                        chart("cost", rows: rows, now: context.date, value: { $0.cost }, hourValue: { $0.cost })
                        chart("tokens", rows: rows, now: context.date, value: { $0.tokens }, hourValue: { $0.tokens })
                    }
                    CardSection(title: "Models", fills: false) { models(rows) }
                    SystemsCardGrid(minimumWidth: 320) {
                        tokenMix(rows)
                        devices(now: context.date)
                    }
                }
            }
        }
    }

    private var heading: some View {
        let title = accounts.count == 1 ? accounts[0].title : AgentUsageRules.providerName(provider)
        let devices = Array(Set(accounts.flatMap(\.devices) + histories.map(\.device))).sorted()
        let subtitle = ([accounts.count > 1 ? "\(accounts.count) accounts" : "AI usage"] + devices).joined(separator: " · ")
        let identity = HStack(alignment: .center, spacing: SystemsDesign.itemGap) {
            AgentMark(provider: provider, size: 46, artwork: artwork(provider))
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
                Text(title).font(SystemsDesign.pageTitleFont).lineLimit(1).accessibilityAddTraits(.isHeader)
                Text(subtitle).font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        // The period sits beside the name while both fit, and under it in a narrow window,
        // so a long account name is never cut short for the picker.
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SystemsDesign.itemGap) {
                identity.fixedSize()
                Spacer(minLength: SystemsDesign.itemGap)
                periodPicker
            }
            VStack(alignment: .leading, spacing: SystemsDesign.itemGap) {
                identity
                periodPicker
            }
        }
    }

    @ViewBuilder private var periodPicker: some View {
        if !histories.isEmpty {
            HistoryRangePicker(selection: Binding(get: { period.rawValue }, set: { period = AgentUsagePeriod(rawValue: $0) ?? period }),
                               options: AgentUsagePeriod.allCases.map(\.rawValue))
                .fixedSize()
        }
    }

    private func limits(_ account: AgentAccount, now: Date) -> some View {
        CardSection(title: account.title, detail: account.checked.map { "Checked " + AgentUsageText.age($0, now: now) }) {
            let open = account.open(at: now)
            if open.isEmpty {
                Text("No current limits").font(SystemsDesign.bodyFont).foregroundStyle(.secondary)
            }
            ForEach(open) { AgentMeter($0, reset: "Resets " + AgentUsageText.moment($0.reset, now: now), tint: tint, now: now) }
            if let total = account.accountTokens {
                HStack {
                    Text("Account tokens, all devices")
                    Spacer()
                    Text(AgentUsageText.tokens(total)).monospacedDigit().foregroundStyle(.secondary)
                }
                .font(SystemsDesign.bodyFont)
            }
            if !account.devices.isEmpty {
                Text("Reported by " + account.devices.joined(separator: ", ")).font(SystemsDesign.captionFont).foregroundStyle(.secondary)
            }
        }
    }

    private func chart(_ measure: String, rows: [AgentUsageDay], now: Date, value: @escaping (AgentUsageDay) -> Double?,
                       hourValue: @escaping (AgentUsageHour) -> Double?) -> some View {
        let buckets = AgentUsageBuckets(rows, period: period, value: value, hourValue: hourValue, now: now)
        let every: String = if buckets.values.count == 1 { "" } else {
            switch buckets.unit {
            case .hour: "Hourly "
            case .day: "Daily "
            case .week: "Weekly "
            case .month: "Monthly "
            }
        }
        let total = measure == "cost" ? AgentUsageText.money(rows.sum(\.cost)) : AgentUsageText.tokens(rows.sum(\.tokens))
        return CardSection(title: every.isEmpty ? measure.capitalized : every + measure, detail: total) {
            DotBars(values: buckets.values, labels: buckets.labels,
                    height: SystemsDesign.chartHeight, tint: tint)
                .accessibilityLabel(measure.capitalized + " per " + String(describing: buckets.unit))
        }
    }

    @ViewBuilder private func models(_ rows: [AgentUsageDay]) -> some View {
        let models = AgentUsageRules.merged(rows).models
        if models.isEmpty {
            Text("No model breakdown in this period").font(SystemsDesign.bodyFont).foregroundStyle(.secondary)
        } else {
            let priced = models.contains { ($0.cost ?? 0) > 0 }
            let top = max(models.map { (priced ? $0.cost : $0.tokens) ?? 0 }.max() ?? 1, .ulpOfOne)
            Grid(alignment: .leading, horizontalSpacing: SystemsDesign.itemGap, verticalSpacing: DesignTokens.Space.row) {
                GridRow {
                    Text("Model")
                    Color.clear.frame(height: 1)
                    Text("Tokens").gridColumnAlignment(.trailing)
                    Text("Cost").gridColumnAlignment(.trailing)
                }
                .font(SystemsDesign.figureLabelFont).foregroundStyle(.secondary)
                ForEach(models, id: \.name) { model in
                    GridRow(alignment: .center) {
                        HStack(spacing: DesignTokens.Space.row) {
                            Group {
                                if let owner = AgentUsageRules.provider(model: model.name) {
                                    AgentMark(provider: owner, size: DesignTokens.Space.item, tile: false, artwork: artwork(owner))
                                } else { Color.clear }
                            }
                            .frame(width: DesignTokens.Space.item, height: DesignTokens.Space.item)
                            Text(model.name).lineLimit(1).truncationMode(.middle)
                        }
                        LevelBar(fraction: ((priced ? model.cost : model.tokens) ?? 0) / top, tint: tint)
                            .frame(minWidth: 80)
                        Text(AgentUsageText.tokens(model.tokens)).monospacedDigit().foregroundStyle(.secondary)
                        Text(AgentUsageText.money(model.cost)).monospacedDigit()
                    }
                    .font(SystemsDesign.bodyFont)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func tokenMix(_ rows: [AgentUsageDay]) -> some View {
        let fields: [(String, Double?)] = [("Input", rows.sum(\.input)), ("Output", rows.sum(\.output)),
                                           ("Cache read", rows.sum(\.cacheRead)), ("Cache write", rows.sum(\.cacheWrite)),
                                           ("Reasoning", rows.sum(\.reasoning))]
        let known = fields.filter { $0.1 != nil }
        return CardSection(title: "Token mix") {
            if known.isEmpty {
                Text("No token detail in this period").font(SystemsDesign.bodyFont).foregroundStyle(.secondary)
            }
            ForEach(known, id: \.0) { label, value in
                HStack { Text(label); Spacer(); Text(AgentUsageText.tokens(value)).monospacedDigit().foregroundStyle(.secondary) }
                    .font(SystemsDesign.bodyFont)
            }
        }
    }

    private func devices(now: Date) -> some View {
        CardSection(title: "Devices") {
            ForEach(histories) { history in
                let own = AgentUsageRules.rows([history], period: period, now: now)
                HStack(spacing: DesignTokens.Space.row) {
                    Image(systemName: "laptopcomputer").foregroundStyle(.secondary).frame(width: SystemsDesign.symbolWidth)
                    Text(history.device).lineLimit(1)
                    Spacer()
                    Text(AgentUsageText.tokens(own.sum(\.tokens))).monospacedDigit().foregroundStyle(.secondary)
                    Text(AgentUsageText.money(own.sum(\.cost))).monospacedDigit()
                }
                .font(SystemsDesign.bodyFont)
            }
        }
    }
}

#endif

extension Array where Element == AgentUsageDay {
    func sum(_ field: KeyPath<AgentUsageDay, Double?>) -> Double? {
        let values = compactMap { $0[keyPath: field] }
        return values.isEmpty ? nil : values.reduce(0, +)
    }
}
