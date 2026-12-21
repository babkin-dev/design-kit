import Foundation
import Testing
@testable import DesignKit

struct AgentUsageTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    private func day(_ date: String, tokens: Double?, cost: Double?, model: String = "claude-opus-5-5") -> AgentUsageDay {
        AgentUsageDay(date: date, tokens: tokens, cost: cost, models: [AgentUsageModel(name: model, tokens: tokens, cost: cost)])
    }

    @Test func periodsAddEveryMacAndKeepMissingFiguresMissing() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12))!
        let a = AgentUsageHistory(id: "a", device: "MacBook", days: [day("2026-12-18", tokens: 100, cost: 1), day("2026-12-10", tokens: 50, cost: nil)])
        let b = AgentUsageHistory(id: "b", device: "Mac mini", days: [day("2026-12-18", tokens: 20, cost: 0.5), day("2026-11-01", tokens: 7, cost: 7)])

        let today = AgentUsageRules.rows([a, b], period: .today, now: now, calendar: calendar)
        #expect(today.count == 1)
        #expect(today[0].tokens == 120)
        #expect(today[0].cost == 1.5)
        #expect(today[0].models.first?.tokens == 120)

        let week = AgentUsageRules.rows([a, b], period: .week, now: now, calendar: calendar)
        #expect(week.map(\.date) == ["2026-12-18"])
        let month = AgentUsageRules.rows([a, b], period: .month, now: now, calendar: calendar)
        #expect(month.map(\.date) == ["2026-12-10", "2026-12-18"])
        #expect(month[0].cost == nil)
        #expect(AgentUsageRules.rows([a, b], period: .all, now: now, calendar: calendar).count == 3)
    }

    @Test func chartsZeroFillDaysAndGroupLongRanges() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 12))!
        let rows = [day("2026-12-16", tokens: 10, cost: 2), day("2026-12-18", tokens: 5, cost: 1)]
        let week = AgentUsageBuckets(rows, period: .week, value: { $0.cost }, now: now, calendar: calendar)
        #expect(week.unit == .day)
        #expect(week.values == [0, 0, 0, 0, 2, 0, 1])
        #expect(week.last == "Today")
        let long = [day("2026-09-01", tokens: 3, cost: 0)] + rows
        let all = AgentUsageBuckets(long, period: .all, value: { $0.tokens }, now: now, calendar: calendar)
        #expect(all.unit == .week)
        #expect(all.values.reduce(0, +) == 18)
    }

    @Test func oneColumnChartsLabelOnlyThatColumn() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!
        let rows = [day("2026-12-01", tokens: 5, cost: 1)]
        for period in [AgentUsagePeriod.today, .all] {
            let buckets = AgentUsageBuckets(rows, period: period, value: { $0.cost }, now: now, calendar: calendar)
            #expect(buckets.values == [1])
            #expect(buckets.labels == [0: buckets.first])
        }
        let week = AgentUsageBuckets(rows, period: .week, value: { $0.cost }, now: now, calendar: calendar)
        #expect(week.labels == [0: week.first, 6: "Today"])
        #expect(AgentUsageBuckets([], period: .all, value: { $0.cost }, now: now, calendar: calendar).labels.count == 1)
    }

    @Test func todayIsDrawnByTheHourWhenAMacReportsHours() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 15, minute: 20))!
        func at(_ hour: Int, day: Int = 18) -> Date { calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour))! }
        var mac = day("2026-12-18", tokens: 30, cost: 3)
        mac.hours = [AgentUsageHour(start: at(9), tokens: 10, cost: 1), AgentUsageHour(start: at(14), tokens: 20, cost: nil),
                     AgentUsageHour(start: at(23, day: 17), tokens: 99, cost: 9)]
        var mini = day("2026-12-18", tokens: 5, cost: 2)
        mini.hours = [AgentUsageHour(start: at(9), tokens: 5, cost: 2)]
        let rows = AgentUsageRules.rows([AgentUsageHistory(id: "a", device: "MacBook", days: [mac]),
                                         AgentUsageHistory(id: "b", device: "Mac mini", days: [mini])],
                                        period: .today, now: now, calendar: calendar)
        let cost = AgentUsageBuckets(rows, period: .today, value: { $0.cost }, hourValue: { $0.cost }, now: now, calendar: calendar)
        #expect(cost.unit == .hour)
        #expect(cost.values.count == 24)
        #expect(cost.values[9] == 3)
        #expect(cost.values[14] == 0)
        #expect(cost.values.reduce(0, +) == 3)
        #expect(Set(cost.labels.keys) == [0, 6, 12, 18])
        let tokens = AgentUsageBuckets(rows, period: .today, value: { $0.tokens }, hourValue: { $0.tokens }, now: now, calendar: calendar)
        #expect(tokens.values[9] == 15)
        #expect(tokens.values[14] == 20)
        // A Mac that sends no hours keeps Today as its one column.
        let plain = AgentUsageBuckets([day("2026-12-18", tokens: 5, cost: 1)], period: .today, value: { $0.cost },
                                      hourValue: { $0.cost }, now: now, calendar: calendar)
        #expect(plain.unit == .day)
        #expect(plain.values == [1])
    }

    @Test func namesAccountsAndModelsAlike() {
        #expect(AgentUsageRules.accountTitle(provider: "claude", account: "work", alias: nil) == "Claude Code · work")
        #expect(AgentUsageRules.accountTitle(provider: "codex", account: "acct-0123456789abcdef", alias: "") == "Codex")
        #expect(AgentUsageRules.accountTitle(provider: "codex", account: "acct-0123456789abcdef", alias: "side") == "Codex · side")
        #expect(AgentUsageRules.provider(model: "claude-sonnet-5-5") == "claude")
        #expect(AgentUsageRules.provider(model: "gpt-5.4-mini") == "codex")
        #expect(AgentUsageRules.provider(model: "o3") == "codex")
        #expect(AgentUsageRules.provider(model: "gemini-3-pro") == "gemini")
        #expect(AgentUsageRules.provider(model: "llama-4") == nil)
        #expect(AgentLimit.name("short", provider: "gemini") == "Day")
        #expect(AgentLimit.name("weekly", provider: "claude") == "Week")
    }

    @Test func cardsShowOnlyOpenSessionAndWeek() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let account = AgentAccount(id: "claude.work", title: "Claude Code · work", devices: ["MacBook"], checked: now, limits: [
            AgentLimit(id: "weekly", provider: "claude", remaining: 30, reset: now.addingTimeInterval(86400), checked: now),
            AgentLimit(id: "sonnet", provider: "claude", remaining: 80, reset: now.addingTimeInterval(86400), checked: now),
            AgentLimit(id: "short", provider: "claude", remaining: 50, reset: now.addingTimeInterval(-1), checked: now),
        ])
        #expect(account.provider == "claude")
        #expect(account.card(at: now).map(\.id) == ["weekly"])
        #expect(account.open(at: now).map(\.id) == ["weekly", "sonnet"])
        #expect(AgentUsageRules.accounts([account], key: "claude").count == 1)
        #expect(AgentUsageRules.accounts([account], key: "claude.other").isEmpty)
    }
}
