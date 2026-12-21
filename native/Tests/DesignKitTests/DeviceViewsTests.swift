import Foundation
import Testing
@testable import DesignKit

struct DeviceViewsTests {
    private let gib = 1_073_741_824.0

    private func grid(_ rows: [[Double?]?], quiet: [DeviceQuietInterval] = [], resolution: Int = 60,
                      availability: DeviceAvailability = DeviceAvailability(coveragePercent: 100)) -> DeviceHistoryGrid {
        DeviceHistoryGrid(window: "24h", resolutionSeconds: resolution, startMilliseconds: 0,
                          endMilliseconds: (rows.count - 1) * resolution * 1000, metrics: DeviceHistoryChart.metrics,
                          values: rows, quiet: quiet, availability: availability)
    }
    private func row(_ cpu: Double) -> [Double?] { [cpu, 50, 0, 50, 0, 0, 60] }

    @Test func macOSVerdictsDecideMemoryAndTemperature() {
        var mac = DeviceVitals(online: true, cpu: 20, memory: 95, temperature: 99, memoryPressure: .normal, thermalState: .fair)
        #expect(mac.pressure(for: "Memory") == .normal, "a busy Mac's memory is fine while macOS says so")
        #expect(mac.pressure(for: "Temperature") == .normal)
        #expect(mac.condition == nil)
        mac.memoryPressure = .warning
        #expect(mac.condition == DeviceCondition(metric: "Memory", pressure: .elevated, label: "Memory pressure warning"))
        mac.thermalState = .critical
        #expect(mac.condition?.label == "Thermal state critical", "the worst reading names the condition")
        #expect(mac.condition(for: "Memory")?.label == "Memory pressure warning")
    }

    @Test func fallbacksUseFiguresAndSwapOnlyRaisesElevatedMemory() {
        var mac = DeviceVitals(online: true, cpu: 72, memory: 85, swapUsed: 95, swapTotal: 100, temperature: 95)
        #expect(mac.pressure(for: "CPU") == .elevated)
        #expect(mac.pressure(for: "Memory") == .high, "full swap raises memory that is already elevated")
        #expect(mac.condition?.label == "Memory pressure high")
        #expect(mac.condition(for: "Temperature")?.label == "Temperature pressure elevated")
        mac.memory = 60
        #expect(mac.pressure(for: "Memory") == .normal, "swap alone is not memory pressure")
        mac.temperature = 90
        #expect(mac.pressure(for: "Temperature") == .normal, "90 °C is ordinary for Apple silicon")
        #expect(mac.pressure(for: "Fans") == nil)
    }

    @Test func offlineHasNoConditionAndNeedsALook() {
        let now = Date(timeIntervalSince1970: 2_000_000_000)
        let offline = DeviceVitals(online: false, cpu: 99)
        #expect(offline.condition == nil)
        #expect(offline.needsLook(lastSeen: now, now: now))
        let busy = DeviceVitals(online: true, cpu: 99)
        #expect(busy.needsLook(lastSeen: now, now: now))
        #expect(!busy.needsLook(lastSeen: now.addingTimeInterval(-16 * 60), now: now), "an old report's readings are not current")
        #expect(!DeviceFreshness.isStale(now.addingTimeInterval(-15 * 60), now: now))
        #expect(!DeviceFreshness.isStale(nil, now: now))
    }

    @Test func batteryAndPowerReadAsOneQuietLine() {
        let laptop = DeviceVitals(online: true, battery: MacOSReading.Battery(percent: 68.4, state: 1), power: 12.06)
        #expect(laptop.readingsLine == "12.1 W · Battery 68% · charging")
        #expect(DeviceVitals(online: true, power: 38.4).readingsLine == "38.4 W")
        #expect(DeviceVitals(online: true).readingsLine == nil)
        let low = DeviceVitals(online: true, battery: MacOSReading.Battery(percent: 8, state: 0))
        #expect(low.condition?.label == "Battery low · 8%")
        #expect(MacOSReading.Battery(percent: nil, state: 1) == nil)
        #expect(MacOSReading.MemoryPressure(reading: 7) == .critical)
    }

    @Test func wordsForFiguresAndCounts() {
        #expect(DeviceText.percent(nil) == "—")
        #expect(DeviceText.temperature(67.4) == "67 °C")
        #expect(DeviceText.capacity(used: 14 * gib, total: 16 * gib) == "14 / 16 GB")
        #expect(DeviceText.platform(os: "darwin", arch: "arm64") == "macOS · Apple silicon")
        #expect(DeviceText.platform(os: "linux", arch: nil) == "linux")
        #expect(DeviceText.count(3, needingLook: 1) == "3 devices · 1 needs a look")
        #expect(DeviceText.count(1, needingLook: 0) == "1 device")
        #expect(DeviceText.age(nil) == "No report")
    }

    @Test func sparksKeepMissingReadingsAsGapsToTheWindowsEnd() {
        let grid = DeviceHistoryGrid(window: "15m", resolutionSeconds: 5, startMilliseconds: 0, endMilliseconds: 20_000,
                                     metrics: ["cpu_pct", "mem_pct", "temp_c"], values: [[12, nil, 50], nil])
        let sparks = DeviceSparks(grid)
        #expect(sparks.cpu == [12, nil, nil, nil])
        #expect(sparks.memory == [nil, nil, nil, nil])
        #expect(sparks.temperature == [50, nil, nil, nil])
        #expect(DeviceSparks.column("power_w", in: grid) == [nil, nil, nil, nil])
    }

    @Test func aGapBreaksTheLineEvenInsideAThinnedGroup() {
        var rows: [[Double?]?] = (0..<12).map { row(Double($0)) }
        rows[5] = nil
        let chart = DeviceHistoryChart.prepare(grid(rows), capacity: DeviceVitals(online: true, memoryTotal: 16 * gib), maxGroups: 2)
        let cpu = chart.series["cpu_pct"] ?? []
        let before = cpu.filter { $0.date.timeIntervalSince1970 < 5 * 60 }, after = cpu.filter { $0.date.timeIntervalSince1970 > 5 * 60 }
        #expect(!before.isEmpty && !after.isEmpty)
        #expect(before.last?.segment != after.first?.segment, "a line must not bridge a missing report")
        #expect(chart.peaks["cpu_pct"] == 11, "the peak survives thinning")
        #expect(chart.series["mem_pct"]?.first?.value == 8, "half of 16 GB, in GB")
    }

    @Test func theStripSeparatesAsleepOffMissingAndPending() {
        var rows: [[Double?]?] = (0..<10).map { row(Double($0)) }
        for index in [2, 3, 5, 7, 9] { rows[index] = nil }
        let quiet = [DeviceQuietInterval(startMilliseconds: 120_000, endMilliseconds: 240_000, reason: "asleep"),
                     DeviceQuietInterval(startMilliseconds: 300_000, endMilliseconds: 360_000, reason: "off")]
        let runs = DeviceHistoryChart.prepare(grid(rows, quiet: quiet), capacity: nil).strip
        #expect(runs.map(\.kind) == [.asleep, .off, .missing, .pending])
        #expect(abs(runs[0].start - 0.2) < 1e-9 && abs(runs[0].end - 0.4) < 1e-9)
    }

    @Test func theStripDescribesReceivedReports() {
        let gaps = DeviceAvailability(outageCount: 1, offlineSeconds: 30, coveragePercent: 50)
        #expect(DeviceHistoryChart.prepare(grid([nil, row(1)], availability: gaps), capacity: nil).reportingSummary
                == "50% reported · 1 gap, 1 min without data")
        let asleep = DeviceAvailability(outageCount: 1, offlineSeconds: 30, coveragePercent: 50, asleepSeconds: 7200, offSeconds: 0)
        #expect(DeviceHistoryChart.prepare(grid([nil, row(1)], availability: asleep), capacity: nil).reportingSummary
                == "50% reported · asleep 2 hr · 1 gap, 1 min without data")
        #expect(DeviceHistoryChart.prepare(grid([row(1)], availability: DeviceAvailability(openOutage: true, coveragePercent: 97)), capacity: nil)
                    .reportingSummary == "97% reported · not reporting now")
    }

    @Test func chartScalesUseRecordedSizesBeforeTheCurrentOnes() {
        let now = DeviceVitals(online: true, memoryTotal: 64 * gib, swapTotal: 4 * gib)
        let past = DeviceStorageSample(memoryUsed: 20 * gib, memoryTotal: 32 * gib, swapTotal: 16 * gib)
        #expect(DeviceChartScale.value(50, metric: "mem_pct", storage: past, capacity: now) == 20)
        #expect(DeviceChartScale.value(50, metric: "mem_pct", storage: nil, capacity: now) == 32)
        #expect(DeviceChartScale.value(50, metric: "mem_pct", storage: nil, capacity: DeviceVitals(online: true)) == nil, "no size, no guess")
        #expect(DeviceChartScale.maximum(metric: "mem_pct", capacity: now, storage: [past], observed: 45) == 64)
        #expect(DeviceChartScale.maximum(metric: "swap_used", capacity: now, storage: [past], observed: 0.8) == 16)
        #expect(DeviceChartScale.maximum(metric: "temp_c", capacity: now, storage: [], observed: 40) == 100)
        #expect(DeviceChartScale.maximum(metric: "power_w", capacity: now, storage: [], observed: 12) == 20)
    }

    @Test func liveSamplesArriveEveryFiveSecondsInChartUnits() {
        let start = Date(timeIntervalSince1970: 1_000)
        let mac = DeviceVitals(online: true, cpu: 30, memoryUsed: 8 * gib, received: 2 * 1024 * 1024)
        let first = DeviceLiveSample.adding(mac, at: start, to: []) ?? []
        #expect(first.first?.values == ["cpu_pct": 30, "net_rx_bps": 2])
        #expect(DeviceLiveSample.adding(mac, at: start.addingTimeInterval(4), to: first) == nil)
        #expect(DeviceLiveSample.adding(mac, at: nil, to: first) == nil)
        #expect(DeviceLiveSample.adding(mac, at: start.addingTimeInterval(5), to: first)?.count == 2)
        #expect(DeviceLiveSample(DeviceVitals(online: false, cpu: 30), date: start).values.isEmpty, "an offline Mac adds a gap")
    }

    @Test func aSummaryNeedsALookOnlyWithReadings() {
        let now = Date.now
        let unreported = DeviceSummary(id: "a", name: "Old Mac", symbol: "desktopcomputer", caption: "Not reporting", vitals: nil, lastSeen: nil)
        #expect(!unreported.needsLook(now: now))
        let offline = DeviceSummary(id: "b", name: "Studio", symbol: "macstudio", caption: "macOS", vitals: DeviceVitals(online: false), lastSeen: now)
        #expect(offline.needsLook(now: now))
    }
}
