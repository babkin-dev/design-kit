#if os(macOS)
import SwiftUI

/// A workspace page's identity: the 26 pt bold title and an optional 12 pt secondary line
/// 4 pt under it. Both stay on one line and truncate at the end; the title is the header.
public struct WorkspacePageTitle: View {
    @Environment(\.kitTheme) private var theme
    let title: String
    let subtitle: String?

    public init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.Space.tight) {
            Text(title).font(theme.type.pageTitleFont).lineLimit(1).truncationMode(.tail)
                .accessibilityAddTraits(.isHeader)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle).font(theme.type.captionFont).foregroundStyle(theme.secondaryStyle).lineLimit(1).truncationMode(.tail)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// A pinned page heading: `WorkspacePageTitle` with the page's controls on the trailing edge,
/// centred on the title block. `WorkspaceHeading` keeps the window-button clearance and moves
/// the controls under the title when the window is too narrow for both.
public struct WorkspacePageHeading<Controls: View>: View {
    let title: String
    let subtitle: String?
    let controls: Controls

    public init(title: String, subtitle: String? = nil, @ViewBuilder controls: () -> Controls) {
        self.title = title
        self.subtitle = subtitle
        self.controls = controls()
    }

    public var body: some View {
        WorkspaceHeading {
            WorkspacePageTitle(title: title, subtitle: subtitle)
        } controls: {
            controls
        }
    }
}

public extension WorkspacePageHeading where Controls == EmptyView {
    init(title: String, subtitle: String? = nil) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}
#endif
