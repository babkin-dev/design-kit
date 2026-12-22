import Foundation
import SwiftUI
#if os(macOS)
import Charts
#endif

// A machine's readings in a compact dashboard: one card per device in fluid columns,
// with its last fifteen minutes, and one page per device with its history. Each app turns
// its reports into these plain values; how they are judged, worded and drawn
// lives only here (rules/primitives/device-views.md).

/// What macOS itself says about a Mac, as the service sends it in a snapshot's `extra`. Each is
/// nil when the agent does not send it, never a guessed zero.
public enum MacOSReading {
    /// `kern.memorystatus_vm_pressure_level` as the service sends it (0, 1, 2).
    public enum MemoryPressure: Int, Sendable {
        case normal, warning, critical
        public var word: String { ["normal", "warning", "critical"][rawValue] }
        /// The service’s `memory_pressure` reading, held to macOS's levels.
        public init(reading: Double) { self = Self(rawValue: min(2, max(0, Int(reading)))) ?? .normal }
    }
    /// `ProcessInfo.thermalState`'s levels (0 nominal … 3 critical).
    public enum ThermalState: Int, Sendable {
        case nominal, fair, serious, critical
        public var word: String { ["nominal", "fair", "serious", "critical"][rawValue] }
        /// The service’s `thermal_state` reading, held to macOS's levels.
        public init(reading: Double) { self = Self(rawValue: min(3, max(0, Int(reading)))) ?? .nominal }
    }
    /// The internal battery as macOS's battery menu shows it.
    public struct Battery: Sendable, Equatable {
        /// `battery_state`: 0 on battery, 1 charging, 2 on power adapter (not charging).
        public enum Source: Int, Sendable {
            case battery, charging, adapter
            public var words: String { ["on battery", "charging", "on power adapter"][rawValue] }
        }
        public let percent: Int
        public let source: Source?

        public init(percent: Int, source: Source?) {
            self.percent = percent
            self.source = source
        }

        /// The service’s `battery_pct` and `battery_state`; nil for a Mac without a battery.
        public init?(percent: Double?, state: Double?) {
            guard let percent else { return nil }
            self.init(percent: Int(percent.rounded()), source: state.flatMap { Source(rawValue: Int($0)) })
        }

        /// macOS warns about a low battery at 10%.
        public var isLow: Bool { percent <= 10 && source == .battery }
    }
}

/// A device's latest readings. Percentages are 0–100, sizes in bytes, rates in bytes per
/// second. A figure the device did not report is nil, never zero.
public struct DeviceVitals: Equatable, Sendable {
    public var online: Bool
    public var cpu: Double?
    public var memory: Double?
    public var disk: Double?
    public var memoryUsed: Double?
    public var memoryTotal: Double?
    public var swapUsed: Double?
    public var swapTotal: Double?
    public var diskUsed: Double?
    public var diskTotal: Double?
    public var temperature: Double?
    public var received: Double?
    public var sent: Double?
    public var memoryPressure: MacOSReading.MemoryPressure?
    public var thermalState: MacOSReading.ThermalState?
    public var battery: MacOSReading.Battery?
    /// The whole Mac's draw in watts (SMC `PSTR`, battery or adapter).
    public var power: Double?

    public init(online: Bool, cpu: Double? = nil, memory: Double? = nil, disk: Double? = nil, memoryUsed: Double? = nil,
                memoryTotal: Double? = nil, swapUsed: Double? = nil, swapTotal: Double? = nil, diskUsed: Double? = nil,
                diskTotal: Double? = nil, temperature: Double? = nil, received: Double? = nil, sent: Double? = nil,
                memoryPressure: MacOSReading.MemoryPressure? = nil, thermalState: MacOSReading.ThermalState? = nil,
                battery: MacOSReading.Battery? = nil, power: Double? = nil) {
        self.online = online
        self.cpu = cpu; self.memory = memory; self.disk = disk
        self.memoryUsed = memoryUsed; self.memoryTotal = memoryTotal; self.swapUsed = swapUsed; self.swapTotal = swapTotal
        self.diskUsed = diskUsed; self.diskTotal = diskTotal; self.temperature = temperature
        self.received = received; self.sent = sent
        self.memoryPressure = memoryPressure; self.thermalState = thermalState; self.battery = battery; self.power = power
    }
}

/// How hard a reading is pressing on the machine.
public enum DevicePressure: Int, Comparable, Sendable {
    case normal, elevated, high

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }
    public var tone: StatusTone {
        switch self {
        case .normal: .success
        case .elevated: .warning
        case .high: .failure
        }
    }
    /// The status symbol beside the colour, so a pressure reads without colour.
    public var symbol: String { ["checkmark.circle.fill", "exclamationmark.triangle.fill", "xmark.octagon.fill"][rawValue] }
}

/// A reading under pressure in macOS's words ("Memory pressure warning") or ours
/// ("CPU pressure elevated").
public struct DeviceCondition: Equatable, Sendable {
    public let metric: String
    public let pressure: DevicePressure
    public let label: String

    public init(metric: String, pressure: DevicePressure, label: String) {
        self.metric = metric; self.pressure = pressure; self.label = label
    }
}

public extension DeviceVitals {
    /// What `pressure` and `condition` judge, in the order the condition names them.
    static let judged = ["Memory", "CPU", "Disk", "Temperature", "Battery"]

    /// One reading's pressure; nil for a reading with no rule. Missing figures count as calm.
    func pressure(for metric: String) -> DevicePressure? {
        func level(_ value: Double, elevated: Double, high: Double) -> DevicePressure {
            value > high ? .high : value >= elevated ? .elevated : .normal
        }
        switch metric {
        case "CPU": return level(cpu ?? 0, elevated: 70, high: 90)
        case "Memory":
            // macOS's own verdict when the service reports it: a healthy Mac keeps most memory busy,
            // so used percent alone calls it pressured when macOS does not.
            if let memoryPressure { return memoryPressure == .critical ? .high : memoryPressure == .warning ? .elevated : .normal }
            // macOS grows swap on demand, so swap only raises memory that is already elevated.
            let used = memory ?? 0
            let state: DevicePressure = used > 92 ? .high : used >= 80 ? .elevated : .normal
            return state == .elevated && pressure(for: "Swap") == .high ? .high : state
        case "Swap":
            let share = (swapTotal ?? 0) > 0 ? (swapUsed ?? 0) / (swapTotal ?? 1) * 100 : 0
            return level(share, elevated: 50, high: 90)
        case "Disk": return level(disk ?? 0, elevated: 85, high: 95)
        case "Temperature":
            // Serious and Critical mean macOS is already slowing the Mac to cool it.
            if let thermalState { return thermalState == .critical ? .high : thermalState == .serious ? .elevated : .normal }
            // Apple silicon runs at 80–95 °C under ordinary load and throttles itself past 100 °C.
            let celsius = temperature ?? 0
            return celsius > 100 ? .high : celsius > 90 ? .elevated : .normal
        case "Battery": return battery?.isLow == true ? .elevated : .normal
        default: return nil
        }
    }

    /// The machine's worst pressure among the judged readings.
    var pressure: DevicePressure { Self.judged.compactMap(pressure(for:)).max() ?? .normal }

    /// The one condition every page shows for a machine under pressure; nil when it is fine
    /// or offline (offline is said on its own).
    var condition: DeviceCondition? {
        let worst = pressure
        guard online, worst > .normal, let metric = Self.judged.first(where: { pressure(for: $0) == worst }) else { return nil }
        return condition(for: metric)
    }

    /// One reading's condition, for a chart panel or a figure's tooltip; nil when it is fine.
    func condition(for metric: String) -> DeviceCondition? {
        guard online, let state = pressure(for: metric), state > .normal else { return nil }
        let label: String
        switch metric {
        case "Memory" where memoryPressure != nil: label = "Memory pressure " + (memoryPressure?.word ?? "")
        case "Temperature" where thermalState != nil: label = "Thermal state " + (thermalState?.word ?? "")
        case "Battery": label = "Battery low · \(battery?.percent ?? 0)%"
        default: label = "\(metric) pressure \(state == .high ? "high" : "elevated")"
        }
        return DeviceCondition(metric: metric, pressure: state, label: label)
    }

    /// "Battery 68% · charging", or nil without a battery.
    var batteryLine: String? {
        battery.map { battery in (["Battery \(battery.percent)%"] + [battery.source?.words].compactMap { $0 }).joined(separator: " · ") }
    }

    /// The card's quiet line under its readings: "12.1 W · Battery 68% · charging", "38.4 W"
    /// on a desktop; nil when the agent sends neither.
    var readingsLine: String? {
        let parts = [power.map(DeviceText.watts), batteryLine].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// Offline, or under pressure while its report is current: what a page counts as needing a look.
    func needsLook(lastSeen: Date?, now: Date = .now) -> Bool {
        !online || (!DeviceFreshness.isStale(lastSeen, now: now) && condition != nil)
    }
}

/// How old a report may be before it is shown as old rather than current.
public enum DeviceFreshness {
    /// The service reports every few seconds, so fifteen minutes without one means it has stopped.
    public static let reportLimit: TimeInterval = 15 * 60

    public static func isStale(_ lastSeen: Date?, now: Date = .now, limit: TimeInterval = reportLimit) -> Bool {
        guard let lastSeen else { return false }
        return now.timeIntervalSince(lastSeen) > limit
    }
}

/// The words both apps use for a device's figures.
public enum DeviceText {
    public static func percent(_ value: Double?) -> String {
        value.map { "\($0.formatted(.number.precision(.fractionLength(0))))%" } ?? "—"
    }
    public static func temperature(_ value: Double?) -> String {
        value.map { "\($0.formatted(.number.precision(.fractionLength(0)))) °C" } ?? "—"
    }
    /// "12.1 W": one decimal, as the device menu shows power.
    public static func watts(_ value: Double) -> String { "\(value.formatted(.number.precision(.fractionLength(1)))) W" }
    public static func gigabytes(_ value: Double?) -> String {
        value.map { ($0 / pow(1024, 3)).formatted(.number.precision(.fractionLength(0...1))) } ?? "—"
    }
    public static func capacity(used: Double?, total: Double?) -> String { "\(gigabytes(used)) / \(gigabytes(total)) GB" }
    public static func bytes(_ value: Double?) -> String {
        value.map { $0 == 0 ? "0 MB" : ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .binary) } ?? "—"
    }
    /// "macOS · Apple silicon" from the service’s `os` and `arch`.
    public static func platform(os: String?, arch: String?) -> String {
        [os == "darwin" ? "macOS" : os, arch == "arm64" ? "Apple silicon" : arch]
            .compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
    /// A report's age: "just now", "5 min ago"; "No report" without one.
    public static func age(_ date: Date?, now: Date = .now) -> String {
        date.map { AgentUsageText.age($0, now: now) } ?? "No report"
    }
    /// A report's moment: "Oct 7, 3:14 PM"; "No report" without one.
    public static func moment(_ date: Date?, now: Date = .now) -> String {
        date.map { AgentUsageText.moment($0, now: now) } ?? "No report"
    }
    /// An old report as information: "Last report Oct 7, 3:14 PM".
    public static func lastReport(_ date: Date, now: Date = .now) -> String { "Last report " + AgentUsageText.moment(date, now: now) }
    /// A page's count: "3 devices · 1 needs a look".
    public static func count(_ devices: Int, needingLook: Int) -> String {
        (["\(devices) \(devices == 1 ? "device" : "devices")"]
            + (needingLook > 0 ? ["\(needingLook) \(needingLook == 1 ? "needs" : "need") a look"] : []))
            .joined(separator: " · ")
    }
}

/// A device card's last few minutes: CPU, memory and temperature, one value per history
/// bucket, oldest first, ending at the window's end. A bucket with no reading (the Mac
/// asleep, off or silent) is nil and draws as a gap, never as zero.
public struct DeviceSparks: Sendable, Equatable {
    public let cpu: [Double?]
    public let memory: [Double?]
    public let temperature: [Double?]

    public init(cpu: [Double?], memory: [Double?], temperature: [Double?]) {
        self.cpu = cpu
        self.memory = memory
        self.temperature = temperature
    }

    public init(_ grid: DeviceHistoryGrid) {
        cpu = Self.column("cpu_pct", in: grid)
        memory = Self.column("mem_pct", in: grid)
        temperature = Self.column("temp_c", in: grid)
    }

    /// One metric's column. Rows count from the window's start, so a short answer is padded
    /// with gaps at the end and the line's right edge is always the window's end.
    public static func column(_ metric: String, in grid: DeviceHistoryGrid) -> [Double?] {
        let step = max(grid.resolutionSeconds, 1) * 1000
        let buckets = max((grid.endMilliseconds - grid.startMilliseconds) / step, 0)
        guard let index = grid.metrics.firstIndex(of: metric) else { return Array(repeating: nil, count: buckets) }
        var column: [Double?] = grid.values.map { row in
            guard let row, index < row.count, let value = row[index], value.isFinite else { return nil }
            return value
        }
        if column.count < buckets { column += Array(repeating: nil, count: buckets - column.count) }
        return column
    }
}

/// Sizes the service recorded with one history bucket, in bytes; nil is unknown.
public struct DeviceStorageSample: Equatable, Sendable {
    public var memoryUsed, memoryTotal, swapTotal, diskUsed, diskTotal: Double?

    public init(memoryUsed: Double? = nil, memoryTotal: Double? = nil, swapTotal: Double? = nil, diskUsed: Double? = nil, diskTotal: Double? = nil) {
        self.memoryUsed = memoryUsed; self.memoryTotal = memoryTotal; self.swapTotal = swapTotal
        self.diskUsed = diskUsed; self.diskTotal = diskTotal
    }
}

/// A silence the device explained: it was asleep, or off or restarting.
public struct DeviceQuietInterval: Equatable, Sendable {
    public let startMilliseconds: Int
    public let endMilliseconds: Int
    /// "asleep" or "off".
    public let reason: String

    public init(startMilliseconds: Int, endMilliseconds: Int, reason: String) {
        self.startMilliseconds = startMilliseconds; self.endMilliseconds = endMilliseconds; self.reason = reason
    }
}

/// How much of a window the service heard from the device, as its server counts it.
public struct DeviceAvailability: Equatable, Sendable {
    public var outageCount: Int
    public var offlineSeconds: Int
    public var openOutage: Bool
    public var coveragePercent: Double
    /// Seconds the device said it was asleep, or off or restarting; nil from older servers.
    public var asleepSeconds: Int?
    public var offSeconds: Int?

    public init(outageCount: Int = 0, offlineSeconds: Int = 0, openOutage: Bool = false, coveragePercent: Double = 0,
                asleepSeconds: Int? = nil, offSeconds: Int? = nil) {
        self.outageCount = outageCount; self.offlineSeconds = offlineSeconds; self.openOutage = openOutage
        self.coveragePercent = coveragePercent; self.asleepSeconds = asleepSeconds; self.offSeconds = offSeconds
    }
}

/// The service’s compact history of one device: row i is the bucket at `startMilliseconds` + i ×
/// resolution, one value per `metrics` column; a nil row is a bucket with no report.
public struct DeviceHistoryGrid: Equatable, Sendable {
    public var window: String
    public var resolutionSeconds: Int
    public var startMilliseconds: Int
    public var endMilliseconds: Int
    public var metrics: [String]
    public var values: [[Double?]?]
    public var storage: [DeviceStorageSample?]
    public var quiet: [DeviceQuietInterval]
    public var availability: DeviceAvailability

    public init(window: String, resolutionSeconds: Int, startMilliseconds: Int, endMilliseconds: Int, metrics: [String],
                values: [[Double?]?], storage: [DeviceStorageSample?] = [], quiet: [DeviceQuietInterval] = [],
                availability: DeviceAvailability = DeviceAvailability()) {
        self.window = window; self.resolutionSeconds = resolutionSeconds
        self.startMilliseconds = startMilliseconds; self.endMilliseconds = endMilliseconds
        self.metrics = metrics; self.values = values; self.storage = storage; self.quiet = quiet; self.availability = availability
    }
}

/// One plotted reading. `segment` changes across a gap, so a line never bridges time with no report.
public struct DeviceChartPoint: Sendable, Equatable, Identifiable {
    public let date: Date
    public let value: Double
    public let segment: Int
    public var id: Date { date }
    public init(date: Date, value: Double, segment: Int) {
        self.date = date; self.value = value; self.segment = segment
    }
}

/// A run of history buckets with no report, as a fraction of the window.
public struct DeviceStripRun: Sendable, Equatable {
    public enum Kind: String, Sendable {
        /// No report and no explanation: the service could not hear the device.
        case missing
        /// The device said it was asleep.
        case asleep
        /// The device restarted: off or restarting.
        case off
        /// The newest bucket, still filling.
        case pending
    }
    public let start: Double
    public let end: Double
    public let kind: Kind
}

/// The device page's chart units: GB for memory, disk and swap, MB/s for the network.
public enum DeviceChartScale {
    public static func value(_ raw: Double, metric: String, storage: DeviceStorageSample?, capacity: DeviceVitals?) -> Double? {
        let gib = 1_073_741_824.0
        switch metric {
        case "mem_pct":
            if let used = storage?.memoryUsed { return used / gib }
            guard let total = capacity?.memoryTotal, total > 0 else { return nil }
            return raw / 100 * total / gib
        case "disk_pct":
            if let used = storage?.diskUsed { return used / gib }
            guard let total = capacity?.diskTotal, total > 0 else { return nil }
            return raw / 100 * total / gib
        case "swap_used": return raw / gib
        case "net_rx_bps", "net_tx_bps": return raw / pow(1024, 2)
        default: return raw
        }
    }

    /// A chart's axis top: the device's capacity for sizes, round numbers for the rest.
    public static func maximum(metric: String, capacity: DeviceVitals?, storage: [DeviceStorageSample?], observed: Double) -> Double {
        let capacities: [Double]
        switch metric {
        case "mem_pct": capacities = storage.compactMap { $0?.memoryTotal } + [capacity?.memoryTotal].compactMap { $0 }
        case "disk_pct": capacities = storage.compactMap { $0?.diskTotal } + [capacity?.diskTotal].compactMap { $0 }
        case "swap_used": capacities = storage.compactMap { $0?.swapTotal } + [capacity?.swapTotal].compactMap { $0 }
        case "temp_c": return max(100, ceil(observed / 10) * 10 + 10)
        case "cpu_pct": return max(100, observed)
        // Watts to the next ten above the peak, so a 12 W laptop reads 0–20 W.
        case "power_w": return max(10, ceil(observed * 1.1 / 10) * 10)
        default: return max(1, observed * 1.1)
        }
        return max(1, (capacities.max() ?? 0) / pow(1024, 3), observed * 1.05)
    }
}

/// A device's history prepared once for drawing: every chart's points, its peak and the
/// reporting strip's runs. Built off the main thread whenever a history read changes, so a
/// page's per-second live updates only compare `revision`s instead of walking every row.
public struct DeviceHistoryChart: Sendable, Equatable {
    public static let metrics = ["cpu_pct", "mem_pct", "swap_used", "disk_pct", "net_rx_bps", "net_tx_bps", "temp_c"]
    /// The ranges a device page offers, shortest first.
    public static let ranges = ["15m", "1h", "24h", "7d", "30d"]

    public let window: String
    public let start: Date
    public let end: Date
    public let resolutionSeconds: Int
    public let series: [String: [DeviceChartPoint]]
    public let peaks: [String: Double]
    public let strip: [DeviceStripRun]
    public let availability: DeviceAvailability
    /// The largest capacity any bucket reported, per metric (memory, disk, swap), in GB.
    public let capacities: [String: Double]
    /// Changes whenever anything drawn changes.
    public let revision: Int

    public static func == (lhs: DeviceHistoryChart, rhs: DeviceHistoryChart) -> Bool { lhs.revision == rhs.revision }

    /// How often a page rereads a range: a short range moves quickly, a long one slowly.
    public static func refresh(_ window: String) -> Duration { .seconds(window == "15m" ? 5 : window == "1h" ? 15 : 60) }

    /// - Parameters:
    ///   - capacity: the device's current sizes, for buckets that recorded none.
    ///   - maxGroups: consecutive reported rows drawn as one minimum and one maximum. Charts
    ///     are a few hundred points wide, so 30 days of 15-minute buckets need no more than
    ///     about 500 points per line; spikes survive because both extremes are kept.
    public static func prepare(_ grid: DeviceHistoryGrid, capacity: DeviceVitals?, maxGroups: Int = 300) -> DeviceHistoryChart {
        let rows = grid.values
        let step = Double(grid.resolutionSeconds)
        let origin = Double(grid.startMilliseconds) / 1000
        let groupSize = max(1, Int((Double(rows.count) / Double(maxGroups)).rounded(.up)))
        var series: [String: [DeviceChartPoint]] = [:]
        var peaks: [String: Double] = [:]
        // Every column the server sent: the seven fixed ones and any device-specific series after them.
        for (column, metric) in grid.metrics.enumerated() {
            var points: [DeviceChartPoint] = []
            points.reserveCapacity(min(rows.count, maxGroups * 2 + 8))
            var segment = 0
            var low: (index: Int, value: Double)?
            var high: (index: Int, value: Double)?
            var groupStart = 0
            func date(_ index: Int) -> Date { Date(timeIntervalSince1970: origin + Double(index) * step) }
            func flush() {
                guard let low, let high else { return }
                for (index, value) in (low.index <= high.index ? [low, high] : [high, low]) where points.last?.date != date(index) {
                    points.append(DeviceChartPoint(date: date(index), value: value, segment: segment))
                }
            }
            for (index, row) in rows.enumerated() {
                let storage = grid.storage.indices.contains(index) ? grid.storage[index] : nil
                guard let row, row.indices.contains(column), let raw = row[column],
                      let value = DeviceChartScale.value(raw, metric: metric, storage: storage, capacity: capacity) else {
                    flush(); low = nil; high = nil
                    if points.last?.segment == segment { segment += 1 }
                    continue
                }
                if low == nil || index - groupStart >= groupSize { flush(); low = nil; high = nil; groupStart = index }
                if low.map({ value < $0.value }) ?? true { low = (index, value) }
                if high.map({ value > $0.value }) ?? true { high = (index, value) }
                peaks[metric] = max(peaks[metric] ?? 0, value)
            }
            flush()
            series[metric] = points
        }

        let strip = stripRuns(grid)
        var capacities: [String: Double] = [:]
        for (metric, keyPath) in [("mem_pct", \DeviceStorageSample.memoryTotal), ("disk_pct", \.diskTotal), ("swap_used", \.swapTotal)] {
            if let largest = grid.storage.compactMap({ $0?[keyPath: keyPath] }).max() { capacities[metric] = largest / pow(1024, 3) }
        }
        var hasher = Hasher()
        hasher.combine(grid.window); hasher.combine(grid.startMilliseconds); hasher.combine(grid.endMilliseconds)
        hasher.combine(grid.resolutionSeconds); hasher.combine(rows.count)
        for metric in grid.metrics {
            hasher.combine(metric)
            for point in series[metric] ?? [] { hasher.combine(point.value); hasher.combine(point.segment) }
        }
        for run in strip { hasher.combine(run.start); hasher.combine(run.kind.rawValue) }
        hasher.combine(grid.availability.outageCount); hasher.combine(grid.availability.openOutage)
        hasher.combine(capacity?.memoryTotal); hasher.combine(capacity?.diskTotal)
        return DeviceHistoryChart(
            window: grid.window, start: Date(timeIntervalSince1970: origin),
            end: Date(timeIntervalSince1970: Double(grid.endMilliseconds) / 1000),
            resolutionSeconds: grid.resolutionSeconds, series: series, peaks: peaks, strip: strip,
            availability: grid.availability, capacities: capacities, revision: hasher.finalize())
    }

    /// Runs of empty buckets: asleep or off where the device explained the silence (a bucket
    /// whose middle lies in a quiet interval), pending for the newest bucket, otherwise missing.
    static func stripRuns(_ grid: DeviceHistoryGrid) -> [DeviceStripRun] {
        let rows = grid.values
        guard !rows.isEmpty else { return [] }
        let quiet = grid.quiet.sorted { $0.startMilliseconds < $1.startMilliseconds }
        let step = grid.resolutionSeconds * 1000
        var runs: [DeviceStripRun] = []
        var cursor = 0
        for (index, row) in rows.enumerated() where row == nil {
            let middle = grid.startMilliseconds + index * step + step / 2
            while cursor < quiet.count, quiet[cursor].endMilliseconds <= middle { cursor += 1 }
            let kind: DeviceStripRun.Kind
            if index == rows.count - 1 { kind = .pending }
            else if cursor < quiet.count, quiet[cursor].startMilliseconds <= middle {
                kind = quiet[cursor].reason == "off" ? .off : .asleep
            } else { kind = .missing }
            let start = Double(index) / Double(rows.count), end = Double(index + 1) / Double(rows.count)
            if let last = runs.last, last.kind == kind, abs(last.end - start) < 1e-9 {
                runs[runs.count - 1] = DeviceStripRun(start: last.start, end: end, kind: kind)
            } else {
                runs.append(DeviceStripRun(start: start, end: end, kind: kind))
            }
        }
        return runs
    }

    /// The strip's words: "97% reported · asleep 5 hr · 2 gaps, 6 min without data".
    public var reportingSummary: String {
        let a = availability
        var parts = ["\(a.coveragePercent.formatted(.number.precision(.fractionLength(0))))% reported"]
        if let asleep = a.asleepSeconds, asleep >= 60 { parts.append("asleep \(Self.duration(asleep))") }
        if let off = a.offSeconds, off >= 60 { parts.append("off \(Self.duration(off))") }
        if a.openOutage { parts.append("not reporting now") }
        else if a.outageCount > 0 {
            parts.append("\(a.outageCount) gap\(a.outageCount == 1 ? "" : "s"), \(Self.duration(a.offlineSeconds)) without data")
        } else { parts.append("no gaps") }
        return parts.joined(separator: " · ")
    }

    /// "40 min", "1 hr", "2 hr 5 min", "3 days".
    static func duration(_ seconds: Int) -> String {
        let minutes = max(1, seconds / 60)
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60, rest = minutes % 60
        if hours >= 48 { return "\(hours / 24) days" }
        return rest == 0 ? "\(hours) hr" : "\(hours) hr \(rest) min"
    }
}

/// One live reading of the device page's charts, in the charts' units, between history reads.
public struct DeviceLiveSample: Equatable, Sendable {
    public let date: Date
    public let values: [String: Double]

    public init(_ vitals: DeviceVitals, date: Date) {
        self.date = date
        guard vitals.online else { values = [:]; return }
        let gib = 1_073_741_824.0
        let raw: [String: Double?] = ["cpu_pct": vitals.cpu, "mem_pct": vitals.memory, "swap_used": vitals.swapUsed, "disk_pct": vitals.disk,
                                      "net_rx_bps": vitals.received, "net_tx_bps": vitals.sent, "temp_c": vitals.temperature, "power_w": vitals.power]
        values = raw.compactMapValues { $0 }.reduce(into: [:]) { values, pair in
            if pair.key == "mem_pct", let used = vitals.memoryUsed { values[pair.key] = used / gib }
            else if pair.key == "disk_pct", let used = vitals.diskUsed { values[pair.key] = used / gib }
            else { values[pair.key] = DeviceChartScale.value(pair.value, metric: pair.key, storage: nil, capacity: vitals) }
        }
    }

    /// The samples with a reading taken at `date` added, at most one each five seconds and
    /// the newest 900 kept; nil when the reading adds nothing.
    public static func adding(_ vitals: DeviceVitals, at date: Date?, to samples: [DeviceLiveSample]) -> [DeviceLiveSample]? {
        guard let date, date.timeIntervalSince(samples.last?.date ?? .distantPast) >= 5 else { return nil }
        return Array((samples + [DeviceLiveSample(vitals, date: date)]).suffix(900))
    }
}

/// One machine as its card shows it.
public struct DeviceSummary: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    /// The machine's kind as an SF Symbol ("macmini", "laptopcomputer").
    public let symbol: String
    /// "macOS · Apple silicon"; for a machine with no readings, why ("Not reporting").
    public let caption: String
    /// Nil when the service does not see the machine: the card keeps its rows hidden and opens nothing.
    public let vitals: DeviceVitals?
    public let lastSeen: Date?
    public let sparks: DeviceSparks?

    public init(id: String, name: String, symbol: String, caption: String, vitals: DeviceVitals?, lastSeen: Date?, sparks: DeviceSparks? = nil) {
        self.id = id; self.name = name; self.symbol = symbol; self.caption = caption
        self.vitals = vitals; self.lastSeen = lastSeen; self.sparks = sparks
    }

    public func needsLook(now: Date = .now) -> Bool { vitals?.needsLook(lastSeen: lastSeen, now: now) ?? false }
}

/// Device card columns: as many as fit at `minimumWidth`, sharing the whole width. The count
/// follows the width, never the number of devices, so one device on a wide window keeps a
/// column's width instead of stretching across the page.
struct DeviceCardColumns: Equatable, Sendable {
    /// More columns than any screen holds at the minimum; bounds the integer conversion.
    static let columnLimit = 32

    let columns: Int
    let width: Double
    let cardWidth: Double

    /// An unspecified or infinite proposal reports up to three columns at the minimum width.
    init(proposedWidth: Double?, minimumWidth: Double, spacing: Double, itemCount: Int) {
        let minimum = max(minimumWidth.isFinite ? minimumWidth : 1, 1)
        let gap = max(spacing.isFinite ? spacing : 0, 0)
        if let proposed = proposedWidth, proposed.isFinite, proposed >= 0 {
            width = proposed
            columns = Int(max(1, min(Double(Self.columnLimit), floor((proposed + gap) / (minimum + gap)))))
        } else {
            columns = max(1, min(itemCount, 3))
            width = minimum * Double(columns) + gap * Double(columns - 1)
        }
        cardWidth = max(0, (width - Double(columns - 1) * gap) / Double(columns))
    }
}

#if os(macOS)

/// One machine as a card: its icon and name, then CPU, Memory and Temp, each a figure beside
/// its last fifteen minutes, then macOS's power line. A problem is one triangle beside the
/// chevron with its words in the tooltip, so every card in a row is one height. The card takes
/// the width it is given; its sparklines grow with it.
public struct DeviceCard: View, Equatable {
    /// A comfortable width for one card on its own.
    public static let width: CGFloat = 340
    /// The narrowest column `DeviceCards` gives a card: room for a typical name, the platform
    /// and the last report's age on one line.
    public static let minimumWidth: CGFloat = 320
    public static let iconSize: CGFloat = 32

    let device: DeviceSummary
    /// The server is unreachable: every report ages, so the card keeps its last readings and
    /// says nothing of it (the app says that once).
    let serverUnreachable: Bool
    /// Inside a grid the card takes its row's height, so a row's edges line up.
    var fillsHeight = false

    public init(_ device: DeviceSummary, serverUnreachable: Bool = false) {
        self.device = device
        self.serverUnreachable = serverUnreachable
    }

    init(_ device: DeviceSummary, serverUnreachable: Bool, fillsHeight: Bool) {
        self.init(device, serverUnreachable: serverUnreachable)
        self.fillsHeight = fillsHeight
    }

    /// The service’s stream changes every device's readings every second, but a card shows rounded
    /// figures, a verdict and an age. Comparing what is shown lets SwiftUI skip every card
    /// whose words did not change.
    private struct Shown: Equatable {
        let online: Bool, stale: Bool, seen: String
        let cpu: String, memory: String, temperature: String, readings: String?
        let conditions: [String?]
        nonisolated init(_ vitals: DeviceVitals, lastSeen: Date?, now: Date) {
            online = vitals.online; stale = DeviceFreshness.isStale(lastSeen, now: now); seen = DeviceText.age(lastSeen, now: now)
            cpu = DeviceText.percent(vitals.cpu); memory = DeviceText.percent(vitals.memory)
            temperature = DeviceText.temperature(vitals.temperature)
            readings = vitals.readingsLine
            conditions = ["CPU", "Memory", "Temperature"].map { vitals.condition(for: $0)?.label } + [vitals.condition?.label]
        }
    }

    nonisolated public static func == (lhs: DeviceCard, rhs: DeviceCard) -> Bool {
        let now = Date.now
        let left = lhs.device, right = rhs.device
        return lhs.serverUnreachable == rhs.serverUnreachable && lhs.fillsHeight == rhs.fillsHeight
            && left.id == right.id && left.name == right.name
            && left.caption == right.caption && left.symbol == right.symbol && left.sparks == right.sparks
            && left.vitals.map { Shown($0, lastSeen: left.lastSeen, now: now) } == right.vitals.map { Shown($0, lastSeen: right.lastSeen, now: now) }
    }

    public var body: some View {
        // Refreshed each minute, so a report that stops arriving turns old on screen.
        TimelineView(.everyMinute) { context in
            let now = context.date
            VStack(alignment: .leading, spacing: SystemsDesign.rowGap + DesignTokens.Space.tight) {
                HStack(alignment: .center, spacing: SystemsDesign.itemGap) {
                    SymbolTile(symbol: device.symbol, size: Self.iconSize)
                    VStack(alignment: .leading, spacing: DesignTokens.Space.hairline) {
                        Text(device.name).font(SystemsDesign.cardTitleFont).lineLimit(1)
                        Text(device.caption).font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if let vitals = device.vitals {
                        if let problem = problem(vitals, now: now) {
                            WarningMark(problem.words, tint: problem.color)
                        } else {
                            // A long name gives way first; the age stays whole.
                            Text("Seen " + DeviceText.age(device.lastSeen, now: now)).font(SystemsDesign.captionFont).foregroundStyle(.secondary)
                                .lineLimit(1).layoutPriority(1).help(DeviceText.moment(device.lastSeen, now: now))
                        }
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.tertiary)
                    }
                }
                readings(now: now)
            }
        }
        .padding(SystemsDesign.cardPadding)
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
        .contentShape(RoundedRectangle(cornerRadius: SystemsDesign.cardRadius))
        .systemsCard(interactive: device.vitals != nil)
    }

    /// A machine the service does not see keeps the same rows, hidden, so every card is one size.
    @ViewBuilder private func readings(now: Date) -> some View {
        let vitals = device.vitals
        let current = vitals.map { $0.online && (serverUnreachable || !DeviceFreshness.isStale(device.lastSeen, now: now)) } ?? false
        VStack(alignment: .leading, spacing: SystemsDesign.rowGap) {
            DeviceSparkRow(title: "CPU", icon: "cpu", tint: SystemsDesign.chart, range: 0...100,
                           condition: current ? vitals?.condition(for: "CPU") : nil,
                           value: current ? DeviceText.percent(vitals?.cpu) : "—", values: device.sparks?.cpu)
            DeviceSparkRow(title: "Memory", icon: "memorychip", tint: SystemsDesign.series(1), range: 0...100,
                           condition: current ? vitals?.condition(for: "Memory") : nil,
                           value: current ? DeviceText.percent(vitals?.memory) : "—", values: device.sparks?.memory)
            DeviceSparkRow(title: "Temp", help: "Temperature", icon: "thermometer.medium", tint: SystemsDesign.series(5), range: 20...100,
                           condition: current ? vitals?.condition(for: "Temperature") : nil,
                           value: current ? DeviceText.temperature(vitals?.temperature) : "—", values: device.sparks?.temperature)
            // What macOS says about power and the battery: one quiet line, never a status. Its
            // place is kept when there is nothing to say, so every card is the same height.
            let line = current ? vitals?.readingsLine : nil
            Label(line ?? "No readings", systemImage: "bolt").font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
                .opacity(line == nil ? 0 : 1).accessibilityHidden(line == nil)
                .help(vitals?.batteryLine == nil ? "The whole Mac's power" : "The whole Mac's power and its battery")
        }
        .opacity(vitals == nil ? 0 : 1)
        .accessibilityHidden(vitals == nil)
    }

    /// Offline (the failed tone), under pressure (its tone), or an old report (grey,
    /// information only); nil when all is well.
    private func problem(_ vitals: DeviceVitals, now: Date) -> (words: String, color: Color)? {
        if !vitals.online { return ("Offline · seen " + DeviceText.age(device.lastSeen, now: now), StatusTone.failure.color) }
        if DeviceFreshness.isStale(device.lastSeen, now: now) {
            if serverUnreachable { return nil }
            return (device.lastSeen.map { DeviceText.lastReport($0, now: now) } ?? "No recent report", Color.secondary)
        }
        guard let condition = vitals.condition else { return nil }
        return (condition.label, condition.pressure.tone.color)
    }
}

/// One reading on a device card: its name and figure, and its last fifteen minutes beside
/// them in the reading's own colour, with gaps where nothing was measured. The figure stays
/// `.primary`: the card's triangle carries the pressure, never a coloured number.
private struct DeviceSparkRow: View {
    let title: String
    /// The full name when the title is shortened ("Temp").
    var help: String? = nil
    let icon: String
    let tint: Color
    let range: ClosedRange<Double>
    var condition: DeviceCondition? = nil
    let value: String
    let values: [Double?]?

    static let figureWidth: CGFloat = 76

    var body: some View {
        HStack(alignment: .center, spacing: SystemsDesign.itemGap) {
            VStack(alignment: .leading, spacing: DesignTokens.Space.hairline) {
                Label { Text(title) } icon: { Image(systemName: icon).foregroundStyle(tint) }
                    .font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
                Text(value).font(SystemsDesign.meterFont).foregroundStyle(.primary).lineLimit(1)
            }
            .frame(width: Self.figureWidth, alignment: .leading)
            Sparkline(values: values ?? [], range: range, tint: tint)
        }
        .help(condition?.label ?? help ?? title)
        .accessibilityElement(children: .combine)
    }
}

/// Every machine as a card in fluid columns: as many columns as fit at `cardWidth` (the
/// narrowest a card gets), sharing the full width, each card filling its column and its row's
/// height. One device on a wide window keeps a column's width rather than stretching. A card
/// with readings opens its device; `accessory` sits over the card's icon (an icon chooser),
/// so a click there is the accessory's and anywhere else opens the device.
public struct DeviceCards<Accessory: View>: View {
    let devices: [DeviceSummary]
    let cardWidth: CGFloat
    let serverUnreachable: Bool
    let open: (DeviceSummary) -> Void
    let accessory: (DeviceSummary) -> Accessory

    /// `cardWidth`: the narrowest column before the grid drops one.
    public init(devices: [DeviceSummary], cardWidth: CGFloat = DeviceCard.minimumWidth, serverUnreachable: Bool = false,
                open: @escaping (DeviceSummary) -> Void, @ViewBuilder accessory: @escaping (DeviceSummary) -> Accessory) {
        self.devices = devices; self.cardWidth = cardWidth; self.serverUnreachable = serverUnreachable
        self.open = open; self.accessory = accessory
    }

    public var body: some View {
        SummaryCardGrid(minimumWidth: cardWidth, spacing: SystemsDesign.cardGap) {
            ForEach(devices) { device in
                let card = DeviceCard(device, serverUnreachable: serverUnreachable, fillsHeight: true)
                ZStack(alignment: .topLeading) {
                    if device.vitals != nil {
                        Button { open(device) } label: { card.equatable() }
                            .buttonStyle(.plain).accessibilityHint("Open \(device.name)")
                    } else {
                        card.equatable()
                    }
                    accessory(device).padding(SystemsDesign.cardPadding)
                }
            }
        }
    }
}

public extension DeviceCards where Accessory == EmptyView {
    init(devices: [DeviceSummary], cardWidth: CGFloat = DeviceCard.minimumWidth, serverUnreachable: Bool = false,
         open: @escaping (DeviceSummary) -> Void) {
        self.init(devices: devices, cardWidth: cardWidth, serverUnreachable: serverUnreachable, open: open) { _ in EmptyView() }
    }
}

/// Places device cards by `DeviceCardColumns`, leading-aligned, each row as tall as its tallest card.
struct SummaryCardGrid: Layout {
    let minimumWidth: CGFloat
    let spacing: CGFloat

    private func measure(width: CGFloat?, subviews: Subviews) -> (sizing: DeviceCardColumns, rows: [CGFloat]) {
        let sizing = DeviceCardColumns(proposedWidth: width.map { Double($0) }, minimumWidth: Double(minimumWidth),
                                       spacing: Double(spacing), itemCount: subviews.count)
        let proposal = ProposedViewSize(width: CGFloat(sizing.cardWidth), height: nil)
        let rows = stride(from: 0, to: subviews.count, by: sizing.columns).map { start in
            subviews[start..<min(start + sizing.columns, subviews.count)].map { $0.sizeThatFits(proposal).height }.max() ?? 0
        }
        return (sizing, rows)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let (sizing, rows) = measure(width: proposal.width, subviews: subviews)
        return CGSize(width: CGFloat(sizing.width), height: rows.reduce(0, +) + spacing * CGFloat(max(0, rows.count - 1)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (sizing, rows) = measure(width: bounds.width, subviews: subviews)
        let cardWidth = CGFloat(sizing.cardWidth)
        var y = bounds.minY
        for (row, height) in rows.enumerated() {
            for column in 0..<sizing.columns {
                let index = row * sizing.columns + column
                guard index < subviews.count else { break }
                subviews[index].place(at: CGPoint(x: bounds.minX + CGFloat(column) * (cardWidth + spacing), y: y),
                                      anchor: .topLeading, proposal: ProposedViewSize(width: cardWidth, height: height))
            }
            y += height + spacing
        }
    }
}

/// A device page's own heading, for an app whose page has no toolbar title: the machine's
/// icon, name and platform, and the range beside them (under them in a narrow window).
public struct DeviceHeading: View {
    let name: String
    let symbol: String
    let subtitle: String
    @Binding var range: String
    let loading: Bool

    public init(name: String, symbol: String, subtitle: String, range: Binding<String>, loading: Bool = false) {
        self.name = name; self.symbol = symbol; self.subtitle = subtitle; _range = range; self.loading = loading
    }

    public var body: some View {
        let identity = HStack(alignment: .center, spacing: SystemsDesign.itemGap) {
            SymbolTile(symbol: symbol, size: 46)
            VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
                Text(name).font(SystemsDesign.pageTitleFont).lineLimit(1).accessibilityAddTraits(.isHeader)
                Text(subtitle).font(SystemsDesign.captionFont).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        let picker = HistoryRangePicker(selection: $range, options: DeviceHistoryChart.ranges, loading: loading).fixedSize()
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SystemsDesign.itemGap) {
                identity.fixedSize()
                Spacer(minLength: SystemsDesign.itemGap)
                picker
            }
            VStack(alignment: .leading, spacing: SystemsDesign.itemGap) {
                identity
                picker
            }
        }
    }
}

/// A device's page under its heading: an old report's notice, the Reporting strip, then the
/// charts in the device menu's order (CPU, Memory, Temperature, Power, Disk, Swap, Network).
/// The app reads the history; this view only draws what it is given.
public struct DeviceDetail: View {
    let vitals: DeviceVitals
    let lastSeen: Date?
    let chart: DeviceHistoryChart?
    let live: [DeviceLiveSample]
    let problem: String?
    let dimmed: Bool
    let serverUnreachable: Bool
    let retry: () -> Void

    /// - Parameters:
    ///   - live: readings since the newest history bucket, drawn after it (the 15-minute range).
    ///   - problem: why the history could not be read: a line above the history on screen, or
    ///     the page's failure with Retry when there is none yet.
    ///   - dimmed: another range is on screen while the chosen one loads.
    ///   - serverUnreachable: the app says so once, so this page's own notices stay quiet.
    public init(vitals: DeviceVitals, lastSeen: Date?, chart: DeviceHistoryChart?, live: [DeviceLiveSample] = [],
                problem: String? = nil, dimmed: Bool = false, serverUnreachable: Bool = false, retry: @escaping () -> Void) {
        self.vitals = vitals; self.lastSeen = lastSeen; self.chart = chart; self.live = live
        self.problem = problem; self.dimmed = dimmed
        self.serverUnreachable = serverUnreachable; self.retry = retry
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SystemsDesign.sectionGap) {
            if !serverUnreachable, DeviceFreshness.isStale(lastSeen), let lastSeen {
                StatusLabel(DeviceText.lastReport(lastSeen), systemImage: "questionmark.circle", tone: .neutral)
                    .font(.callout).foregroundStyle(.secondary)
            }
            if let chart {
                VStack(alignment: .leading, spacing: SystemsDesign.sectionGap) {
                    if let problem, !serverUnreachable { StatusLabel(problem: problem, tone: .warning).font(.callout) }
                    DeviceReportingStrip(chart: chart).equatable()
                    DeviceChartPanels(vitals: vitals, chart: chart, live: live)
                }
                // The previous range stays, dimmed, until the chosen one arrives.
                .opacity(dimmed ? 0.5 : 1)
            } else if let problem {
                Group {
                    if serverUnreachable { Color.clear } else { PageStatus(kind: .failed, title: "History unavailable", detail: problem, retry: retry) }
                }
                .frame(minHeight: 450)
            } else {
                PageStatus(kind: .loading, title: "Loading history").frame(minHeight: 450)
            }
        }
    }
}

/// How much of the window the service heard from the device: green while it reported, grey where
/// The device said it was asleep or off (information, not a problem), red where nothing
/// arrived and nothing explains it, with the same facts in words beside it. One `Canvas`
/// of a few runs, not a shape per bucket.
private struct DeviceReportingStrip: View, Equatable {
    let chart: DeviceHistoryChart
    nonisolated static func == (lhs: Self, rhs: Self) -> Bool { lhs.chart.revision == rhs.chart.revision }

    var body: some View {
        let summary = chart.reportingSummary
        CardSection(title: "Reporting", detail: summary, fills: false) {
            Canvas { context, size in
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(SystemsDesign.ok.opacity(0.55)))
                for run in chart.strip {
                    let rect = CGRect(x: run.start * size.width, y: 0, width: max((run.end - run.start) * size.width, 1), height: size.height)
                    // Clear the green first, so a gap reads as its own colour rather than a blend.
                    context.fill(Path(rect), with: .color(SystemsDesign.cardBackground))
                    switch run.kind {
                    case .missing: context.fill(Path(rect), with: .color(SystemsDesign.failed.opacity(0.75)))
                    // The last bucket is still filling: a missing report there is pending.
                    case .pending: context.fill(Path(rect), with: .color(SystemsDesign.failed.opacity(0.3)))
                    case .asleep: context.fill(Path(rect), with: .color(Color.secondary.opacity(0.25)))
                    case .off: context.fill(Path(rect), with: .color(Color.secondary.opacity(0.5)))
                    }
                }
            }
            .frame(height: 12)
            .clipShape(RoundedRectangle(cornerRadius: SystemsDesign.smallRadius))
            .accessibilityLabel("Reporting: \(summary)")
            HStack {
                Text(AgentUsageText.moment(chart.start))
                Spacer()
                Text(AgentUsageText.moment(chart.end))
            }
            .font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// The device page's charts, up to three side by side. One series is the one chart colour
/// on every panel; only Network has two (received, sent).
private struct DeviceChartPanels: View {
    let vitals: DeviceVitals
    let chart: DeviceHistoryChart
    let live: [DeviceLiveSample]

    /// Power appears only for a Mac that reports it.
    private var definitions: [(String, String, Color)] {
        [("cpu_pct", "CPU", SystemsDesign.chart), ("mem_pct", "Memory", SystemsDesign.chart), ("temp_c", "Temperature", SystemsDesign.chart)]
            + (vitals.power != nil || chart.series["power_w"] != nil ? [("power_w", "Power", SystemsDesign.chart)] : [])
            + [("disk_pct", "Disk", SystemsDesign.chart), ("swap_used", "Swap", SystemsDesign.chart), ("net_rx_bps", "Network", SystemsDesign.series(0))]
    }
    /// The panels whose pressure is a verdict and the reading it is judged by; swap alone is
    /// part of Memory's, and Power carries the battery's.
    private static let judged: [String: String] = ["CPU": "CPU", "Memory": "Memory", "Disk": "Disk", "Temperature": "Temperature", "Power": "Battery"]

    /// The live samples after the last history bucket, each starting a new segment after a
    /// pause of ten seconds or more.
    private func livePoints(_ metric: String, after history: [DeviceChartPoint]) -> [DeviceChartPoint] {
        var result: [DeviceChartPoint] = []
        var segment = history.last?.segment ?? 0
        var last = history.last?.date
        for sample in live where sample.date > (history.last?.date ?? .distantPast) {
            guard let value = sample.values[metric] else { segment += 1; last = nil; continue }
            if let previous = last, sample.date.timeIntervalSince(previous) >= 10 { segment += 1 }
            result.append(DeviceChartPoint(date: sample.date, value: value, segment: segment))
            last = sample.date
        }
        return result
    }

    private func unit(_ metric: String) -> String {
        switch metric { case "cpu_pct": "%"; case "mem_pct", "swap_used", "disk_pct": "GB"; case "net_rx_bps": "MB/s"; case "power_w": "W"; default: "°C" }
    }

    private func value(_ metric: String, peak: Double) -> String {
        guard vitals.online else { return "—" }
        switch metric {
        case "cpu_pct": return DeviceText.percent(vitals.cpu)
        case "mem_pct":
            // macOS's own word beside the size while it is fine; a warning is the condition line's.
            return ["\(DeviceText.capacity(used: vitals.memoryUsed, total: vitals.memoryTotal)) · \(DeviceText.percent(vitals.memory))",
                    vitals.condition(for: "Memory") == nil ? vitals.memoryPressure.map { "pressure \($0.word)" } : nil].compactMap { $0 }.joined(separator: " · ")
        case "power_w":
            return [vitals.power.map(DeviceText.watts) ?? "—", vitals.batteryLine].compactMap { $0 }.joined(separator: " · ")
        case "swap_used":
            // macOS resizes swap on demand, so today's swap size is not a ceiling for the window:
            // when the plotted peak exceeds it, name the peak so the header and the axis agree.
            let currentTotal = (vitals.swapTotal ?? 0) / pow(1024, 3)
            if peak > currentTotal { return "\(DeviceText.gigabytes(vitals.swapUsed)) GB · peak \(peak.formatted(.number.precision(.fractionLength(0...1)))) GB" }
            return (vitals.swapTotal ?? 0) > 0 ? DeviceText.capacity(used: vitals.swapUsed, total: vitals.swapTotal) : "Not configured"
        case "disk_pct": return "\(DeviceText.capacity(used: vitals.diskUsed, total: vitals.diskTotal)) · \(DeviceText.percent(vitals.disk))"
        case "net_rx_bps": return "↓\(DeviceText.bytes(vitals.received))/s · ↑\(DeviceText.bytes(vitals.sent))/s"
        default:
            return [DeviceText.temperature(vitals.temperature),
                    vitals.condition(for: "Temperature") == nil ? vitals.thermalState.map { "thermal state \($0.word)" } : nil]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    /// The axis top from the capacities the history and the device report, never from a walk
    /// over every bucket.
    private func maximum(_ metric: String, observed: Double) -> Double {
        let gib = 1_073_741_824.0
        let capacity: Double? = switch metric {
        case "mem_pct": max(chart.capacities[metric] ?? 0, (vitals.memoryTotal ?? 0) / gib)
        case "disk_pct": max(chart.capacities[metric] ?? 0, (vitals.diskTotal ?? 0) / gib)
        case "swap_used": max(chart.capacities[metric] ?? 0, (vitals.swapTotal ?? 0) / gib)
        default: nil
        }
        if let capacity { return max(1, capacity, observed * 1.05) }
        return DeviceChartScale.maximum(metric: metric, capacity: vitals, storage: [], observed: observed)
    }

    var body: some View {
        SystemsCardGrid(minimumWidth: SystemsDesign.deviceColumnWidth, maximumColumns: 3, spacing: SystemsDesign.cardGap) {
            ForEach(definitions, id: \.0) { metric, title, color in
                let history = chart.series[metric] ?? []
                let live = livePoints(metric, after: history)
                let sentHistory = metric == "net_rx_bps" ? chart.series["net_tx_bps"] ?? [] : []
                let sentLive = metric == "net_rx_bps" ? livePoints("net_tx_bps", after: sentHistory) : []
                let peak = max(chart.peaks[metric] ?? 0, live.map(\.value).max() ?? 0)
                CardSection(title: title) {
                    // The current value on its own line, at its natural size; it wraps rather than shrinks.
                    // A reading under pressure says so beside the value, in words and symbol.
                    Self.reading(value(metric, peak: peak), condition: Self.judged[title].flatMap { vitals.condition(for: $0) })
                        .font(.callout.monospacedDigit())
                        .fixedSize(horizontal: false, vertical: true)
                    if history.isEmpty && live.isEmpty {
                        Text(metric == "swap_used" && (vitals.swapTotal ?? 0) == 0 ? "No swap configured"
                             : metric == "power_w" && chart.series["power_w"] == nil ? "No history yet" : "No samples")
                            .foregroundStyle(.secondary).frame(maxWidth: .infinity).frame(height: SystemsDesign.chartHeight)
                    } else {
                        let sentPeak = max(chart.peaks["net_tx_bps"] ?? 0, sentLive.map(\.value).max() ?? 0)
                        DevicePlot(revision: chart.revision, history: history, live: live, sentHistory: sentHistory, sentLive: sentLive,
                                   title: title, unit: unit(metric), color: color,
                                   timeRange: chart.start...max(chart.end, live.last?.date ?? .distantPast),
                                   maximum: maximum(metric, observed: max(peak, metric == "net_rx_bps" ? sentPeak : 0)),
                                   showsDates: chart.window == "7d" || chart.window == "30d")
                            .equatable()
                            .frame(height: SystemsDesign.chartHeight)
                        if metric == "net_rx_bps" {
                            HStack(spacing: SystemsDesign.itemGap) {
                                Label { Text("Received") } icon: { Circle().fill(color).frame(width: 7, height: 7) }
                                Label { Text("Sent") } icon: { Circle().fill(SystemsDesign.series(1)).frame(width: 7, height: 7) }
                            }.font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    /// A panel's reading line: the value, then any warning beside it ("77% · ⚠ CPU pressure
    /// elevated"), in the same place Temperature names macOS's thermal state.
    static func reading(_ value: String, condition: DeviceCondition?) -> Text {
        let reading = Text(value).foregroundStyle(.secondary)
        guard let condition else { return reading }
        let tone = condition.pressure.tone.color
        return reading + Text(" · ").foregroundStyle(.secondary)
            + Text(Image(systemName: condition.pressure.symbol)).foregroundStyle(tone)
            + Text(" " + condition.label).foregroundStyle(tone)
    }
}

/// The live value labels change every second; the plot changes only with a new history (its
/// `revision`), a new live sample or a new scale. Equality compares those instead of every
/// point, so a second's update rebuilds no chart.
private struct DevicePlot: View, Equatable {
    let revision: Int
    let history: [DeviceChartPoint]
    let live: [DeviceChartPoint]
    let sentHistory: [DeviceChartPoint]
    let sentLive: [DeviceChartPoint]
    let title: String
    let unit: String
    let color: Color
    let timeRange: ClosedRange<Date>
    let maximum: Double
    let showsDates: Bool

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.revision == rhs.revision && lhs.title == rhs.title && lhs.maximum == rhs.maximum && lhs.timeRange == rhs.timeRange
            && lhs.showsDates == rhs.showsDates && lhs.live == rhs.live && lhs.sentLive == rhs.sentLive
    }

    var body: some View {
        Chart {
            ForEach(history) { point in
                LineMark(x: .value("Time", point.date), y: .value(title, point.value), series: .value("Segment", point.segment))
                    .foregroundStyle(color).interpolationMethod(.linear)
            }
            ForEach(live) { point in
                LineMark(x: .value("Time", point.date), y: .value(title, point.value), series: .value("Segment", point.segment))
                    .foregroundStyle(color).interpolationMethod(.linear)
            }
            ForEach(sentHistory + sentLive) { point in
                LineMark(x: .value("Time", point.date), y: .value("Sent", point.value), series: .value("Segment", "sent-\(point.segment)"))
                    .foregroundStyle(SystemsDesign.series(1))
            }
        }
        .chartXScale(domain: timeRange)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 3)) { tick in
                AxisGridLine()
                AxisValueLabel(format: showsDates ? .dateTime.month().day() : .dateTime.hour().minute(),
                               anchor: tick.index == tick.count - 1 ? .topTrailing : .top, collisionResolution: .greedy)
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { tick in
                AxisGridLine()
                AxisValueLabel { if let value = tick.as(Double.self) { Text("\(value.formatted(.number.precision(.fractionLength(0...1))))\(unit == "%" ? "" : " ")\(unit)") } }
            }
        }
        .chartYScale(domain: 0...maximum)
    }
}

#endif
