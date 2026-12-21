import CoreGraphics

/// When the Mac window is too narrow for the contextual pane beside a page:
/// below these widths the pane folds away, keeping the icon rail, and comes
/// back once the window is wide enough again (a choice made by hand wins).
public enum WorkspacePane {
    /// Calendar's grid needs more room than the other pages.
    public static func collapseWidth(calendar: Bool) -> CGFloat { calendar ? 1050 : 900 }

    public static func collapses(width: CGFloat, calendar: Bool) -> Bool {
        width < collapseWidth(calendar: calendar)
    }
}

/// The transcript column's widths on the Mac meeting page.
public enum TranscriptColumn {
    public static let standardWidth: Double = 420
    /// The narrowest it is drawn; dragged past `hideBelow` and let go, it hides.
    public static let minimum: CGFloat = 260
    public static let hideBelow: CGFloat = 200
    /// The document beside it keeps this much, so its player and speakers never squeeze.
    public static let documentMinimum: CGFloat = 320

    /// The widest it can be in a page `total` wide.
    public static func widest(total: CGFloat) -> CGFloat { max(total - documentMinimum, minimum) }

    /// The width drawn for a stored width in a page `total` wide.
    public static func width(_ stored: Double, total: CGFloat) -> CGFloat {
        min(max(CGFloat(stored), minimum), widest(total: total))
    }
}
