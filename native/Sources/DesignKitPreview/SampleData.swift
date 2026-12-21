#if os(macOS)
import Foundation
import DesignKit
import SwiftUI

/// Invented values only: the catalogue never reads a network, a file or a person's data.
enum Sample {
    static let now = Date()
    static func minutes(_ value: Double) -> Date { now.addingTimeInterval(value * 60) }
    static func days(_ value: Double) -> Date { now.addingTimeInterval(value * 86_400) }

    // MARK: Tasks

    struct TaskItem: Identifiable {
        enum State: CaseIterable { case toDo, inProgress, blocked, done
            var title: String { ["To Do", "In Progress", "Blocked", "Done"][index] }
            var symbol: String { ["circle", "circle.lefthalf.filled", "exclamationmark.circle", "checkmark.circle.fill"][index] }
            var tone: StatusTone { [.neutral, .accent, .warning, .success][index] }
            private var index: Int { Self.allCases.firstIndex(of: self)! }
        }
        let id = UUID()
        let title: String
        var state: State
        let project: String
        let projectColour: Int
        let due: String?
        let subtasks: (done: Int, total: Int)?
        let notes: Bool
        let depth: Int
    }

    static let tasks: [(String, [TaskItem])] = [
        ("Today", [
            TaskItem(title: "Review the onboarding copy", state: .inProgress, project: "Website", projectColour: 0, due: "Today", subtasks: (2, 5), notes: true, depth: 0),
            TaskItem(title: "Trim the hero paragraph", state: .done, project: "Website", projectColour: 0, due: "Today", subtasks: nil, notes: false, depth: 1),
            TaskItem(title: "Book the workshop room", state: .toDo, project: "Studio", projectColour: 2, due: "Today", subtasks: nil, notes: false, depth: 0),
        ]),
        ("This week", [
            TaskItem(title: "Send the quarterly summary", state: .blocked, project: "Operations", projectColour: 3, due: "Thu", subtasks: nil, notes: true, depth: 0),
            TaskItem(title: "Plan the spring trip", state: .toDo, project: "Personal", projectColour: 1, due: "Fri", subtasks: (0, 3), notes: false, depth: 0),
        ]),
    ]

    // MARK: Records and feed

    struct Session: Identifiable {
        let id = UUID()
        let date: Date
        let title: String
        let symbol: String
        let distance: String
        let time: String
    }

    static let sessions: [Session] = [
        Session(date: days(-1), title: "Morning run", symbol: "figure.run", distance: "6.2 km", time: "32 min"),
        Session(date: days(-2), title: "Strength", symbol: "dumbbell", distance: "—", time: "45 min"),
        Session(date: days(-4), title: "Evening ride", symbol: "figure.outdoor.cycle", distance: "18.4 km", time: "51 min"),
        Session(date: days(-6), title: "Swim", symbol: "figure.pool.swim", distance: "1.2 km", time: "28 min"),
    ]

    static func shortDay(_ date: Date) -> String { date.formatted(.dateTime.month(.abbreviated).day()) }

    // MARK: Activity

    static let recovery: [Double?] = [62, 70, 58, nil, 74, 81, 77, 69, 72, 66, 79, 84, 80, 76]
    static let heartVariability: [Double?] = [48, 52, 45, 50, 55, 58, nil, 54, 57, 53, 60, 62, 59, 61]
    static let restingHeart: [Double?] = [56, 55, 57, 56, 54, 53, 54, 55, 53, 52, 53, 52, 51, 52]
    static let steps: [Double] = [6_200, 8_400, 11_200, 4_300, 9_800, 12_400, 7_600, 10_100, 8_900, 5_400, 9_300, 13_200, 11_800, 7_200]

    // MARK: Devices and agents

    static let devices: [DeviceSummary] = [
        DeviceSummary(id: "studio", name: "Studio Mac", symbol: "macmini", caption: "macOS · Apple silicon",
                      vitals: DeviceVitals(online: true, cpu: 18, memory: 61, disk: 42, memoryUsed: 19.5, memoryTotal: 32, diskUsed: 420, diskTotal: 1000, temperature: 46),
                      lastSeen: minutes(-1),
                      sparks: DeviceSparks(cpu: [12, 18, 22, 15, nil, 19, 24, 18], memory: [58, 60, 61, 61, 62, 61, 60, 61], temperature: [44, 45, 46, 46, 47, 46, 45, 46])),
        DeviceSummary(id: "laptop", name: "Travel laptop", symbol: "laptopcomputer", caption: "macOS · Apple silicon",
                      vitals: DeviceVitals(online: true, cpu: 72, memory: 88, disk: 91, memoryUsed: 14, memoryTotal: 16, diskUsed: 465, diskTotal: 512, temperature: 71,
                                           memoryPressure: .warning, battery: MacOSReading.Battery(percent: 38, source: .battery)),
                      lastSeen: minutes(-3),
                      sparks: DeviceSparks(cpu: [40, 55, 63, 70, 72, 68, 75, 72], memory: [80, 83, 86, 88, 88, 87, 89, 88], temperature: [60, 64, 67, 70, 71, 70, 72, 71])),
        DeviceSummary(id: "server", name: "Home server", symbol: "server.rack", caption: "Linux · x86-64",
                      vitals: DeviceVitals(online: false), lastSeen: minutes(-90), sparks: nil),
    ]

    static let agents: [AgentAccount] = [
        AgentAccount(id: "claude.work", title: "Claude · Work", devices: ["Studio Mac"], checked: minutes(-2), limits: [
            AgentLimit(id: "short", provider: "claude", remaining: 64, reset: minutes(140), checked: minutes(-2)),
            AgentLimit(id: "weekly", provider: "claude", remaining: 22, reset: days(3), checked: minutes(-2), runsOut: days(2)),
        ]),
        AgentAccount(id: "codex.personal", title: "Codex · Personal", devices: ["Studio Mac", "Travel laptop"], checked: minutes(-5), limits: [
            AgentLimit(id: "short", provider: "codex", remaining: 91, reset: minutes(260), checked: minutes(-5)),
            AgentLimit(id: "weekly", provider: "codex", remaining: 70, reset: days(5), checked: minutes(-5)),
        ]),
    ]
}
#endif
