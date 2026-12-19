import Foundation

/// Axis of a two-document split. `horizontal` is side-by-side (a vertical
/// divider); `vertical` is stacked (a horizontal divider).
public enum SplitAxis: String, Equatable, CaseIterable {
    case horizontal
    case vertical
}

public enum SplitOpenError: Error, Equatable {
    /// Secondary path is the same file as the window's primary document.
    case sameAsPrimary
    /// Secondary path is already open as an `NSDocument` in another window.
    case alreadyOpen
}

/// Validates whether a file can be opened as the second pane of a split.
public enum SplitOpen {
    public static func validate(secondary: URL, primary: URL?, alreadyOpen: [URL]) throws {
        let secondaryKey = secondary.standardizedFileURL
        if let primary, primary.standardizedFileURL == secondaryKey {
            throw SplitOpenError.sameAsPrimary
        }
        if alreadyOpen.contains(where: { $0.standardizedFileURL == secondaryKey }) {
            throw SplitOpenError.alreadyOpen
        }
    }
}

/// File-backed companion document shown in the second editor pane.
public struct SplitDocumentState: Equatable {
    public var fileURL: URL
    public var text: String
    public var lastSavedText: String
    public var viewMode: ViewMode
    public var axis: SplitAxis

    public init(
        fileURL: URL,
        text: String,
        axis: SplitAxis,
        viewMode: ViewMode = .edit
    ) {
        self.fileURL = fileURL
        self.text = text
        self.lastSavedText = text
        self.viewMode = viewMode
        self.axis = axis
    }

    public var isDirty: Bool { text != lastSavedText }

    public mutating func markSaved() {
        lastSavedText = text
    }
}
