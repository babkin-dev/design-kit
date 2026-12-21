#if os(macOS)
import AppKit
import DesignKit
import SwiftUI

/// `swift run DesignKitPreview` opens the catalogue. `--capture <folder>` writes every section
/// in light and dark as PNGs without showing a window, then quits (docs/preview.md).
@main
enum DesignKitPreviewMain {
    @MainActor static func main() {
        let arguments = CommandLine.arguments
        if let flag = arguments.firstIndex(of: "--capture") {
            let folder = arguments.indices.contains(flag + 1) ? arguments[flag + 1] : "captures"
            let only = arguments.firstIndex(of: "--section").flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil }
            Capture.run(into: URL(fileURLWithPath: folder, isDirectory: true), only: only)
        } else {
            DesignKitPreviewApp.main()
        }
    }
}

struct DesignKitPreviewApp: App {
    init() { NSApplication.shared.setActivationPolicy(.regular) }

    var body: some Scene {
        Window("Design Kit", id: "catalogue") {
            CatalogueWindow()
                .frame(minWidth: 900, minHeight: 600)
                .tint(SystemsDesign.neutralTint)
                .modifier(MainWindowChrome())
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 860)
    }
}

enum PreviewAppearance: String, CaseIterable, Hashable {
    case light, dark, compare
    var title: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        case .compare: "Side by Side"
        }
    }
}

struct CatalogueWindow: View {
    @State private var adjustments = Adjustments()
    @State private var query = ""
    @State private var section: CatalogueSection = Self.initialSection
    @State private var appearance: PreviewAppearance = Self.initialAppearance

    var body: some View {
        HStack(spacing: 0) {
            WorkspaceSidebarFrame {
                ForEach(Family.allCases) { family in
                    let matches = family.matching(query)
                    if !matches.isEmpty {
                        EyebrowText(family.rawValue.capitalized)
                            .padding(.horizontal, DesignTokens.Space.row)
                            .padding(.top, DesignTokens.Space.row)
                        ForEach(matches) { item in
                            WorkspaceRow(title: item.title, symbol: item.symbol, count: nil, selected: item == section) { section = item }
                                .accessibilityAddTraits(item == section ? .isSelected : [])
                        }
                    }
                }
                if Family.allCases.allSatisfy({ $0.matching(query).isEmpty }) {
                    Text("No matches").foregroundStyle(.secondary)
                }
            } footer: {
                // The real footer is a specimen under Sidebar; its appearance switch would fight this window's control.
                Text("Sample data · no network").font(SystemsDesign.captionFont).foregroundStyle(.tertiary)
                    .padding(.horizontal, DesignTokens.Space.row)
            }
            VStack(spacing: 0) {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Find components", text: $query)
                        .textFieldStyle(.plain)
                        .onSubmit {
                            if let match = Family.allCases.flatMap({ $0.matching(query) }).first { section = match }
                        }
                    if !query.isEmpty {
                        Button("Clear search", systemImage: "xmark.circle.fill") { query = "" }
                            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                    }
                    Spacer()
                    ToolbarSegments("Appearance", selection: $appearance, options: PreviewAppearance.allCases.map { ($0, $0.title) })
                }
                .padding(.horizontal, DesignTokens.Space.item)
                .frame(height: DesignTokens.Workspace.toolbarHeight)
                pages
            }
            .background(SystemsDesign.pageBackground, in: .rect(cornerRadius: SystemsDesign.panelRadius, style: .continuous))
            .padding([.vertical, .trailing], SystemsDesign.panelInset)
        }
        .background(SystemsDesign.chromeBackground.ignoresSafeArea())
        .onChange(of: appearance, initial: true) { _, value in
            NSApp.appearance = value == .dark ? NSAppearance(named: .darkAqua) : NSAppearance(named: .aqua)
        }
    }

    @ViewBuilder private var pages: some View {
        if appearance == .compare {
            HStack(spacing: 0) {
                AppearancePane(name: .aqua) { scrolling }
                AppearancePane(name: .darkAqua) { scrolling }
            }
            .clipShape(.rect(cornerRadius: SystemsDesign.panelRadius, style: .continuous))
        } else {
            scrolling
        }
    }

    private var scrolling: some View {
        ScrollView { CataloguePage(section: section, adjustments: adjustments).id(section) }
            .scrollIndicators(.never)
            .background(SystemsDesign.pageBackground)
    }

    private static var initialSection: CatalogueSection {
        UserDefaults.standard.string(forKey: "previewSection").flatMap(CatalogueSection.init(rawValue:)) ?? .playground
    }
    // Not "appearance": the kit's own System/Light/Dark switch stores that key.
    private static var initialAppearance: PreviewAppearance {
        UserDefaults.standard.string(forKey: "previewAppearance").flatMap(PreviewAppearance.init(rawValue:)) ?? .light
    }
}

/// One half of Side by Side: a hosting view with its own appearance, so the kit's adaptive
/// colours resolve as they would in a window of that appearance.
struct AppearancePane<Content: View>: NSViewRepresentable {
    let name: NSAppearance.Name
    @ViewBuilder let content: Content

    func makeNSView(context: Context) -> NSHostingView<AnyView> {
        let view = NSHostingView(rootView: root)
        view.sizingOptions = []
        view.appearance = NSAppearance(named: name)
        return view
    }

    func updateNSView(_ view: NSHostingView<AnyView>, context: Context) {
        view.rootView = root
        view.appearance = NSAppearance(named: name)
    }

    private var root: AnyView {
        AnyView(content
            .environment(\.colorScheme, name == .darkAqua ? .dark : .light)
            .tint(SystemsDesign.neutralTint)
            .modifier(MainWindowChrome()))
    }
}

/// Draws each section offscreen in both appearances. A real window backs the hosting view, so
/// AppKit controls (switches, pop-ups, menus) draw as they do on screen.
@MainActor enum Capture {
    static var width: CGFloat { UserDefaults.standard.bool(forKey: "narrow") ? 330 : 1100 }

    static func run(into folder: URL, only: String?) {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sections = CatalogueSection.allCases.filter { only == nil || $0.rawValue == only }
        for section in sections {
            for (suffix, name) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
                let url = folder.appendingPathComponent("\(section.rawValue)-\(suffix).png")
                if write(section, appearance: name, to: url) { print(url.path) } else { print("failed: \(url.path)") }
            }
        }
        exit(0)
    }

    private static func write(_ section: CatalogueSection, appearance: NSAppearance.Name, to url: URL) -> Bool {
        let options = Adjustments()
        if UserDefaults.standard.bool(forKey: "narrow") {
            options.disabled = true
            options.expanded = true
        }
        let page = CataloguePage(section: section, adjustments: options)
            .frame(width: width)
            .background(SystemsDesign.pageBackground)
            .environment(\.colorScheme, appearance == .darkAqua ? .dark : .light)
            .tint(SystemsDesign.neutralTint)
            .scrollIndicators(.never)
            .focusEffectDisabled()
        let host = NSHostingView(rootView: page)
        host.appearance = NSAppearance(named: appearance)
        let window = NSWindow(contentRect: NSRect(x: -10_000, y: -10_000, width: width, height: 800),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        settle()
        let height = max(host.fittingSize.height, 200)
        window.setContentSize(NSSize(width: width, height: height))
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        settle()
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return false }
        host.cacheDisplay(in: host.bounds, to: rep)
        window.close()
        guard let data = rep.representation(using: .png, properties: [:]) else { return false }
        return (try? data.write(to: url)) != nil
    }

    private static func settle() {
        for _ in 0..<4 { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
    }
}
#else
@main
enum DesignKitPreviewMain {
    static func main() { print("The design kit preview runs on macOS.") }
}
#endif
