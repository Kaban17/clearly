import AppKit
import ClearlyCore

/// Notification channels paired between `EditorView` and `PreviewView`
/// for cross-pane jumps (click a heading / find-result in one pane and
/// scroll the other to the same line).
extension Notification.Name {
    static let scrollPreviewToLine = Notification.Name("ClearlyScrollPreviewToLine")
    static let flushEditorBuffer = Notification.Name("ClearlyFlushEditorBuffer")
    static let highlightTextInEditor = Notification.Name("ClearlyHighlightTextInEditor")
    static let highlightTextInPreview = Notification.Name("ClearlyHighlightTextInPreview")
    /// Posted when an editor or preview pane becomes the user's target.
    /// `userInfo["positionSyncID"]` identifies the pane.
    static let paneDidActivate = Notification.Name("ClearlyPaneDidActivate")
}

extension Notification {
    /// Notifications that include `positionSyncID` only apply to that pane.
    /// Older posters omit the key and still reach every pane.
    func isForPane(_ positionSyncID: String) -> Bool {
        guard let id = userInfo?["positionSyncID"] as? String else { return true }
        return id == positionSyncID
    }
}

/// Holds a weak reference to the currently focused `ClearlyTextView`.
/// Menu commands (formatting, etc.) target whichever editor most
/// recently became key. Without `WorkspaceManager` to track multi-doc
/// activation, this is the simplest stand-in that works under
/// `DocumentGroup`'s one-window-per-document model.
@MainActor
final class ActiveEditor {
    static let shared = ActiveEditor()
    weak var textView: ClearlyTextView?
    private init() {}
}
