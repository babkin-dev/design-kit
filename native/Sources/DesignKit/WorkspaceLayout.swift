import CoreGraphics

public enum WorkspacePane {
    public static let defaultBreakpoint: CGFloat = 900

    public static func collapses(width: CGFloat, below threshold: CGFloat = defaultBreakpoint) -> Bool {
        width.isFinite && width > 0 && width < threshold
    }
}

/// A host can collapse the inspector when the available width cannot accommodate both columns.
public struct InspectorSizing: Equatable, Sendable {
    public let minimum: CGFloat
    public let contentMinimum: CGFloat
    public let hideBelow: CGFloat

    public init(minimum: CGFloat, contentMinimum: CGFloat, hideBelow: CGFloat = 0) {
        self.minimum = minimum.isFinite ? max(0, minimum) : 0
        self.contentMinimum = contentMinimum.isFinite ? max(0, contentMinimum) : 0
        self.hideBelow = hideBelow.isFinite ? min(self.minimum, max(0, hideBelow)) : 0
    }

    public func width(_ requested: CGFloat, available: CGFloat) -> CGFloat? {
        guard available.isFinite, available >= minimum + contentMinimum else { return nil }
        return min(max(minimum, requested.isFinite ? requested : minimum), available - contentMinimum)
    }

    public func shouldDismiss(draggedWidth: CGFloat) -> Bool {
        draggedWidth.isFinite && draggedWidth < hideBelow
    }
}
