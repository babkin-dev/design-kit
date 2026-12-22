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

    // MARK: Measurements and progress

    static let devices: [MetricGroup] = [
        .init(id: "desk", title: "Studio", detail: "Online", rows: [
            .init(id: "load", label: "Load", value: "18%", samples: [0.12, 0.18, 0.22, 0.15, nil, 0.19, 0.24, 0.18]),
            .init(id: "memory", label: "Memory", value: "61%", fraction: 0.61)
        ]),
        .init(id: "portable", title: "Laptop", detail: "Online", rows: [
            .init(id: "load", label: "Load", value: "72%", fraction: 0.72),
            .init(id: "memory", label: "Memory", value: "88%", fraction: 0.88)
        ]),
        .init(id: "server", title: "Server", detail: "Offline", rows: [])
    ]

    static let progress: [MetricGroup] = [
        .init(id: "a", title: "Workspace A", rows: [
            .init(id: "day", label: "Today", value: "36%", fraction: 0.36),
            .init(id: "week", label: "Week", value: "78%", fraction: 0.78, note: "Near quota")
        ]),
        .init(id: "b", title: "Workspace B", rows: [
            .init(id: "day", label: "Today", value: "9%", fraction: 0.09),
            .init(id: "week", label: "Week", value: "30%", fraction: 0.30)
        ])
    ]
}
#endif
