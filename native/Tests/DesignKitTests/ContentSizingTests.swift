import Testing
@testable import DesignKit

struct ContentSizingTests {
    private func columns(_ width: Double?, items: Int = 6, minimum: Double = 320) -> DeviceCardColumns {
        DeviceCardColumns(proposedWidth: width, minimumWidth: minimum, spacing: 16, itemCount: items)
    }

    @Test func deviceCardsFillTheCommonPageWidths() {
        let narrow = columns(584), medium = columns(824), wide = columns(1236)
        #expect(narrow.columns == 1 && narrow.cardWidth == 584)
        #expect(medium.columns == 2 && medium.cardWidth == 404)
        #expect(wide.columns == 3 && abs(wide.cardWidth - 401.333) < 0.01)
        for sizing in [narrow, medium, wide] {
            let used = sizing.cardWidth * Double(sizing.columns) + 16 * Double(sizing.columns - 1)
            #expect(abs(used - sizing.width) < 1e-9, "the columns fill the width")
            #expect(sizing.cardWidth >= 320)
        }
    }

    @Test func oneDeviceKeepsAColumnsWidthOnAWideWindow() {
        let lone = columns(1236, items: 1)
        #expect(lone.columns == 3, "the column count follows the width, not the device count")
        #expect(lone.cardWidth < 420)
        let huge = columns(2560, items: 1)
        #expect(huge.cardWidth >= 320 && huge.cardWidth < 400)
    }

    @Test func deviceColumnsSurviveOddProposals() {
        #expect(columns(nil, items: 2).columns == 2 && columns(nil, items: 2).width == 656)
        #expect(columns(.infinity, items: 5).columns == 3)
        #expect(columns(.nan, items: 0).columns == 1)
        #expect(columns(-10).columns == 3, "a negative proposal reads as unspecified")
        #expect(columns(0).columns == 1 && columns(0).cardWidth == 0)
        #expect(columns(200).columns == 1 && columns(200).cardWidth == 200, "below the minimum one card takes what there is")
        #expect(columns(1e300).columns == DeviceCardColumns.columnLimit)
        #expect(DeviceCardColumns(proposedWidth: 500, minimumWidth: 0, spacing: .nan, itemCount: 1).columns >= 1)
    }

    @Test func aNarrowFactStripWrapsInEvenRows() {
        func facts(_ count: Int, width: Double, balanced: Bool = true) -> Int {
            CardGridSizing(proposedWidth: width, minimumWidth: 132, maximumColumns: count, spacing: 24, itemCount: count, balancesRows: balanced).columns
        }
        #expect(facts(4, width: 500, balanced: false) == 3, "unbalanced, four facts would wrap 3 + 1")
        #expect(facts(4, width: 500) == 2)
        #expect(facts(4, width: 300) == 2)
        #expect(facts(4, width: 250) == 1)
        #expect(facts(4, width: 700) == 4)
        #expect(facts(5, width: 650) == 3, "five facts wrap 3 + 2")
        #expect(facts(6, width: 650) == 3, "six facts wrap 3 + 3")
        #expect(facts(0, width: 500) == 1)
    }
}
