import Foundation

/// One release note: what a merged change did for the person using the app,
/// in plain language, and what to check by hand. A release build writes every
/// note into the app as `WhatsNew.json`, stamped with the versions it shipped in.
public struct WhatsNewEntry: Codable, Sendable, Equatable, Identifiable {
    public let id: String
    public let title: String
    /// The day it landed, "YYYY-MM-DD".
    public let date: String
    /// The versions it shipped in, by component ("macos", "ios", "backend").
    public let versions: [String: String]
    public let new: [String]
    public let improved: [String]
    public let fixed: [String]
    /// What to check by hand.
    public let toTry: [String]

    public init(id: String, title: String, date: String, versions: [String: String],
                new: [String] = [], improved: [String] = [], fixed: [String] = [], toTry: [String] = []) {
        self.id = id; self.title = title; self.date = date; self.versions = versions
        self.new = new; self.improved = improved; self.fixed = fixed; self.toTry = toTry
    }

    enum CodingKeys: String, CodingKey { case id, title, date, versions, new, improved, fixed, toTry = "try" }
}

/// Every release note the app carries, newest first.
public struct WhatsNew: Codable, Sendable, Equatable {
    public let schema: Int
    public let entries: [WhatsNewEntry]

    public init(schema: Int = 1, entries: [WhatsNewEntry]) { self.schema = schema; self.entries = entries }

    /// The notes inside the app; nil in a build made without them (a local Debug build).
    public static func bundled(_ bundle: Bundle = .main) -> WhatsNew? {
        bundle.url(forResource: "WhatsNew", withExtension: "json").flatMap(load)
    }

    public static func load(from url: URL) -> WhatsNew? {
        guard let data = try? Data(contentsOf: url), let notes = try? JSONDecoder().decode(WhatsNew.self, from: data), notes.schema == 1 else { return nil }
        return notes
    }

    /// One version's notes as What's New shows them: the day, the version and
    /// every note's bullets under New, Improved, Fixed and To try.
    public struct Release: Equatable, Sendable, Identifiable {
        public let id: String
        /// The newest note's day, "YYYY-MM-DD".
        public let date: String
        /// "1.100.0", "Server 1.71.0", or nil before it is released.
        public let version: String?
        public let new: [String]
        public let improved: [String]
        public let fixed: [String]
        public let toTry: [String]
        public let titles: [String]
    }

    /// The notes grouped by the version of `component` they shipped in, newest
    /// first. A note that did not change that app (a server fix) keeps a
    /// release of its own, named by the server's version.
    public func releases(for component: String) -> [Release] {
        var order: [String] = []
        var grouped: [String: [WhatsNewEntry]] = [:]
        for entry in entries {
            let key: String
            if let version = entry.versions[component] { key = component + ":" + version }
            else if let server = entry.versions["backend"] { key = "backend:" + server }
            else { key = "next:" + entry.id }
            if grouped[key] == nil { order.append(key) }
            grouped[key, default: []].append(entry)
        }
        return order.compactMap { key in
            guard let notes = grouped[key], let first = notes.first else { return nil }
            let version: String? = if let mine = first.versions[component] { mine }
                else if let server = first.versions["backend"] { "Server " + server } else { nil }
            return Release(id: key, date: notes.map(\.date).max() ?? first.date, version: version,
                           new: notes.flatMap(\.new), improved: notes.flatMap(\.improved),
                           fixed: notes.flatMap(\.fixed), toTry: notes.flatMap(\.toTry), titles: notes.map(\.title))
        }
    }

    /// The release that brought `version` of `component`, for the notice after an update.
    public func release(_ version: String, for component: String) -> Release? {
        releases(for: component).first { $0.id == component + ":" + version }
    }
}

/// How every window of an app looks: as the system does, or always light or always dark.
/// Stored per Mac under `key`; an app applies it before its first window draws and
/// whenever the switch changes it.
public enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
    case system, light, dark
    public static let key = "appearance"
    public var id: Self { self }

    public var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    public var symbol: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    /// The choice after this one: System, Light, Dark, then System again.
    public var next: AppAppearance {
        let all = Self.allCases
        return all[((all.firstIndex(of: self) ?? 0) + 1) % all.count]
    }

    public static var saved: AppAppearance {
        AppAppearance(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .system
    }
}
