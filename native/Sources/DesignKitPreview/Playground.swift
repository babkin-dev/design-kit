#if os(macOS)
import SwiftUI
import DesignKit

enum Family: String, CaseIterable, Identifiable {
    case explore, foundations, controls, patterns, data
    var id: Self { self }
    var sections: [CatalogueSection] {
        switch self {
        case .explore: [.playground]
        case .foundations: [.typography, .colour]
        case .controls: [.buttons, .menus, .sheets]
        case .patterns: [.sidebar, .settings, .states, .tasks, .records]
        case .data: [.cards, .activity, .devices, .progress]
        }
    }
    func matching(_ query: String) -> [CatalogueSection] {
        sections.filter { query.isEmpty || [rawValue, $0.title, $0.summary, $0.keywords].joined(separator: " ").localizedCaseInsensitiveContains(query) }
    }
}

extension CatalogueSection {
    var keywords: String {
        switch self {
        case .playground: "choicegroup reveal picker disclosure surface theme copy code"
        case .buttons: "action toggle quietbuttonstyle"
        case .menus: "picker combobox select chooser"
        case .cards: "sparkline chart graph metric levelbar"
        case .sheets: "modal dialog"
        default: rawValue
        }
    }
}

enum SampleTheme: String, CaseIterable {
    case standard, slate, sage, amber
    var name: String { rawValue.capitalized }
    var theme: KitTheme {
        switch self {
        case .standard: .standard
        case .slate: .slate
        case .sage: .sage
        case .amber: .amber
        }
    }
}

@Observable final class Adjustments {
    var style = KitSurface.outline
    var theme = SampleTheme.standard
    var disabled = false
    var expanded = false
    var range = "Week"
}

struct Playground: View {
    @Bindable var options: Adjustments
    @State private var copied: String?
    private var snippet: String {
        """
        import DesignKit
        import SwiftUI

        struct RangeControl: View {
            @State private var range = "Week"
            @State private var expanded = false
            var body: some View {
                VStack(alignment: .leading) {
                    ChoiceGroup("Period", selection: $range,
                        options: ["Day", "Week", "Month"], name: { $0 }) { value, selected in
                        Text(value).kitSurface(.\(options.style.rawValue), selected: selected)
                    }
                    Reveal("Details", expanded: $expanded) { open in
                        Label("Details", systemImage: open ? "chevron.down" : "chevron.right")
                    } content: { Text(range) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .kitTheme(.\(options.theme.rawValue))
                .disabled(\(options.disabled))
            }
        }
        """
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SystemsDesign.sectionGap) {
            Specimen("Appearance") {
                ViewThatFits(in: .horizontal) {
                    HStack { surfaces; Spacer(); disabled }
                    VStack(alignment: .leading) { surfaces; disabled }
                }
            }
            Specimen("Theme comparison · choose a theme to copy") {
                SystemsCardGrid(minimumWidth: 260, maximumColumns: 2) {
                    ForEach(SampleTheme.allCases, id: \.self) { sample in
                        ThemeCard(sample: sample, options: options).kitTheme(sample.theme)
                    }
                }
            }
            VStack(alignment: .leading, spacing: SystemsDesign.rowGap) {
                HStack {
                    EyebrowText("SwiftUI · " + options.theme.name)
                    Spacer()
                    Button(copied == snippet ? "Copied" : "Copy code", systemImage: "doc.on.doc") {
                        NSPasteboard.general.clearContents()
                        if NSPasteboard.general.setString(snippet, forType: .string) { copied = snippet }
                    }.buttonStyle(.plain).foregroundStyle(.secondary)
                }
                ScrollView(.horizontal) { Text(snippet).font(.system(.caption, design: .monospaced)).textSelection(.enabled).fixedSize() }.scrollIndicators(.never)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(DesignTokens.Space.card).systemsCard()
            }
        }
    }
    private var surfaces: some View {
        ToolbarSegments("Surface", selection: $options.style, options: KitSurface.allCases.map { ($0, $0.rawValue.capitalized) })
    }
    private var disabled: some View { Toggle("Disabled", isOn: $options.disabled).toggleStyle(.accentSwitch) }
}

private struct ThemeCard: View {
    let sample: SampleTheme
    @Bindable var options: Adjustments
    @Environment(\.kitTheme) var theme
    private var selected: Bool { sample == options.theme }
    private var readings: [Double?] {
        let points: [Double?] = [5, 4, 5, 6, 4, 7, 6, 8, 7, 8, 5, 6, 8, 9, 6, 7, 9, 8, 10, 9]
        switch options.range {
        case "Day": return Array(points.suffix(8))
        case "Week": return Array(points.suffix(14))
        default: return points
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.item) {
            Button { options.theme = sample } label: {
                HStack {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? theme.accent : Color.secondary)
                    Text(sample.name).font(SystemsDesign.sectionTitleFont)
                    Spacer()
                    Text("Radius \(Int(theme.radius)) · Inset \(Int(theme.inset))").font(SystemsDesign.captionFont).foregroundStyle(.secondary)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
            Sparkline(values: readings, range: 0...11, tint: theme.accent, height: DesignTokens.Space.block)
                .accessibilityLabel("Example trend")
            VStack(alignment: .leading, spacing: DesignTokens.Space.row) {
                ChoiceGroup("Period", selection: $options.range, options: ["Day", "Week", "Month"], name: { $0 }) { value, chosen in
                    Text(value).kitSurface(options.style, selected: chosen)
                }
                Reveal("Details", expanded: $options.expanded) { open in
                    Label("Details", systemImage: open ? "chevron.down" : "chevron.right")
                } content: { Text(options.range) }
            }.disabled(options.disabled)
        }.padding(DesignTokens.Space.card).systemsCard(accent: selected ? theme.accent : nil)
    }
}
#endif
