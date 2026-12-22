import Foundation

public enum ViewMode: String, CaseIterable {
    case edit
    case wysiwyg
    case preview
}

/// Represents a single document that is currently open in the editor.
/// Can be either file-backed (has a fileURL) or untitled (in-memory only).
public struct OpenDocument: Identifiable {
    public let id: UUID
    public var fileURL: URL?
    public var text: String
    public var lastSavedText: String
    public var untitledNumber: Int?
    public var viewMode: ViewMode = .edit
    public var conflictOutcome: ConflictResolver.Outcome?

    public init(id: UUID = UUID(), fileURL: URL? = nil, text: String = "", lastSavedText: String = "", untitledNumber: Int? = nil, viewMode: ViewMode = .edit, conflictOutcome: ConflictResolver.Outcome? = nil) {
        self.id = id
        self.fileURL = fileURL
        self.text = text
        self.lastSavedText = lastSavedText
        self.untitledNumber = untitledNumber
        self.viewMode = viewMode
        self.conflictOutcome = conflictOutcome
    }

    public var isDirty: Bool { text != lastSavedText }
    public var isUntitled: Bool { fileURL == nil }
    public var hasConflict: Bool { conflictOutcome != nil }

    public var displayName: String {
        if let url = fileURL { return url.lastPathComponent }
        if let n = untitledNumber, n > 1 { return "Untitled \(n)" }
        return "Untitled"
    }
}

/// ⌘1…⌘9 address the tab strip from left to right. A position with no open
/// tab is not a selection — the shortcut must not create or wrap.
public enum VisibleTabSelection {
    public static func index(visiblePosition: Int, tabCount: Int) -> Int? {
        guard (1...9).contains(visiblePosition), visiblePosition <= tabCount else { return nil }
        return visiblePosition - 1
    }
}
