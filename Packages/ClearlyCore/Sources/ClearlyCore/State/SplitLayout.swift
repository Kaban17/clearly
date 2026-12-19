import Foundation

/// Orientation of the two-file split in the Mac detail column.
/// `.horizontal` is side-by-side (Split Right); `.vertical` is stacked (Split Down).
public enum SplitAxis: String, Equatable, Sendable, CaseIterable {
    case horizontal
    case vertical
}

public enum SplitOpenError: Error, Equatable {
    /// Both panes would show the same open document.
    case sameDocument
}

/// Two independent documents shown at once. `leadingID` is left (horizontal)
/// or top (vertical); `trailingID` is the other pane. Focus lives outside
/// this type (`WorkspaceManager.activeDocumentID`).
public struct SplitLayout: Equatable, Sendable {
    public var axis: SplitAxis
    public var leadingID: UUID
    public var trailingID: UUID

    public init(axis: SplitAxis, leadingID: UUID, trailingID: UUID) throws {
        guard leadingID != trailingID else { throw SplitOpenError.sameDocument }
        self.axis = axis
        self.leadingID = leadingID
        self.trailingID = trailingID
    }

    public func contains(_ id: UUID) -> Bool {
        id == leadingID || id == trailingID
    }

    public func otherID(than id: UUID) -> UUID? {
        if id == leadingID { return trailingID }
        if id == trailingID { return leadingID }
        return nil
    }

    /// Replace one pane's document. Refuses if `newID` is already the other pane.
    public func replacing(_ oldID: UUID, with newID: UUID) -> Result<SplitLayout, SplitOpenError> {
        guard contains(oldID) else { return .success(self) }
        guard newID != oldID else { return .success(self) }
        if contains(newID) { return .failure(.sameDocument) }
        var next = self
        if leadingID == oldID {
            next.leadingID = newID
        } else {
            next.trailingID = newID
        }
        return .success(next)
    }

    /// Document that remains visible after `id` leaves the split. Nil if `id` is not in the layout.
    public func survivor(afterClosing id: UUID) -> UUID? {
        otherID(than: id)
    }
}
