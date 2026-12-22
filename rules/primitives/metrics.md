# Measurements and progress

Use `MetricGrid` when the last row should preserve column width. For a small group that should fill the available width, use `SystemsCardGrid`. Each row in a metric grid grows to its tallest card.

```swift
import SwiftUI
import DesignKit

struct ReadingProgress: View {
    var body: some View {
        MetricGrid {
            MetricCard(MetricGroup(id: "one", title: "Volume one", rows: [
                MetricReading(id: "read", label: "Pages", value: "24 of 40",
                              fraction: 0.6, samples: [0.1, nil, 0.35, 0.6]),
                MetricReading(id: "notes", label: "Bookmarks", value: "3")
            ]))
        }
    }
}
```

Supply stable, unique IDs. The caller formats values and determines any note or warning. Fractions and samples use the range 0 through 1. Values outside that range clamp at the ends. Missing and non-finite samples break the line. Missing fractions omit the meter. Put the important information in the text so a chart can be safely hidden from VoiceOver.

Use `MetricRow` inside a custom card for independent tints or additional actions. Use `Sparkline` directly for a different scale.
