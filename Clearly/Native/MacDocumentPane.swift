import SwiftUI
import ClearlyCore

/// One independent editor/preview stack bound to a single open document.
/// Used once for the single-pane layout and twice when the detail column is split.
struct MacDocumentPane: View {
    @Bindable var workspace: WorkspaceManager
    let documentID: UUID
    let isFocused: Bool
    var findState: FindState?
    var outlineState: OutlineState?
    var jumpToLineState: JumpToLineState?
    var statusBarState: StatusBarState?

    @AppStorage("editorFontSize") private var fontSize: Double = 16
    @AppStorage("previewFontFamily") private var previewFontFamily: String = "sanFrancisco"
    @AppStorage(WYSIWYGExperiment.userDefaultsKey) private var wysiwygExperimentEnabled: Bool = false
    @AppStorage("contentWidth") private var contentWidth: String = "default"
    @AppStorage("showLineNumbers") private var showLineNumbers: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            if let outcome = conflictOutcome {
                ConflictBannerView(outcome: outcome) {
                    NSWorkspace.shared.activateFileViewerSelecting([outcome.siblingURL])
                }
            }

            ZStack {
                editorPane
                    .opacity(renderMode == .edit ? 1 : 0)
                    .allowsHitTesting(renderMode == .edit)
                previewPane
                    .opacity(renderMode == .preview ? 1 : 0)
                    .allowsHitTesting(renderMode == .preview)
                if wysiwygExperimentEnabled && renderMode == .wysiwyg {
                    wysiwygPane
                }
            }
            .layoutPriority(1)
        }
        .animation(Theme.Motion.smooth, value: renderMode)
    }

    private var document: OpenDocument? {
        workspace.openDocuments.first(where: { $0.id == documentID })
    }

    private var fileURL: URL? { document?.fileURL }

    private var paneMode: ViewMode {
        if isFocused { return workspace.currentViewMode }
        return document?.viewMode ?? .edit
    }

    /// Unfocused WYSIWYG is shown as preview so the singleton Tiptap session
    /// stays attached to the focused pane.
    private var renderMode: ViewMode {
        if !isFocused && paneMode == .wysiwyg { return .preview }
        return paneMode
    }

    private var conflictOutcome: ConflictResolver.Outcome? {
        if isFocused { return workspace.currentConflictOutcome }
        return document?.conflictOutcome
    }

    private var positionSyncID: String { documentID.uuidString }

    private var contentWidthEm: CGFloat? {
        switch contentWidth {
        case "narrow": return 36
        case "medium": return 48
        case "wide":   return 60
        default:       return nil
        }
    }

    private var editorPane: some View {
        EditorView(
            text: workspace.documentTextBinding(for: documentID),
            fontSize: CGFloat(fontSize),
            fileURL: fileURL,
            mode: renderMode,
            positionSyncID: positionSyncID,
            findState: isFocused ? findState : nil,
            outlineState: isFocused ? outlineState : nil,
            extraTopInset: 0,
            showLineNumbers: showLineNumbers,
            jumpToLineState: isFocused ? jumpToLineState : nil,
            statusBarState: isFocused ? statusBarState : nil,
            needsTrafficLightClearance: false,
            contentWidthEm: contentWidthEm,
            documentID: documentID,
            claimsFocus: isFocused && renderMode == .edit,
            onActivate: { workspace.focusDocument(documentID) }
        )
    }

    private var wysiwygPane: some View {
        _ = workspace.vaultIndexRevision
        return WYSIWYGView(
            text: workspace.documentTextBinding(for: documentID),
            fontSize: CGFloat(fontSize),
            fileURL: fileURL,
            documentID: documentID,
            documentEpoch: isFocused ? workspace.documentEpoch : 0,
            wikiTargets: wikiTargets,
            tagTargets: tagTargets,
            contentWidthEm: contentWidthEm,
            findState: isFocused ? findState : nil,
            outlineState: isFocused ? outlineState : nil,
            onMarkdownLinkClicked: { href in
                workspace.focusDocument(documentID)
                openMarkdownLink(href)
            },
            onWikiLinkClicked: { target, heading in
                workspace.focusDocument(documentID)
                navigateToWikiLink(target: target, heading: heading)
            },
            onTagClicked: { tagName in
                NotificationCenter.default.post(
                    name: .init("ClearlyFilterByTag"),
                    object: nil,
                    userInfo: ["tag": tagName]
                )
            },
            onFlushContent: { text in
                let binding = workspace.documentTextBinding(for: documentID)
                guard text != binding.wrappedValue else { return }
                binding.wrappedValue = text
            }
        )
    }

    private var previewPane: some View {
        _ = workspace.vaultIndexRevision
        return PreviewView(
            markdown: workspace.documentTextBinding(for: documentID).wrappedValue,
            fontSize: CGFloat(fontSize),
            fontFamily: previewFontFamily,
            mode: renderMode,
            positionSyncID: positionSyncID,
            fileURL: fileURL,
            findState: isFocused ? findState : nil,
            outlineState: isFocused ? outlineState : nil,
            onTaskToggle: { line, checked in
                workspace.toggleTask(at: line, checked: checked, documentID: documentID)
            },
            onWikiLinkClicked: { target, heading in
                workspace.focusDocument(documentID)
                navigateToWikiLink(target: target, heading: heading)
            },
            onTagClicked: { tag in
                NotificationCenter.default.post(
                    name: .init("ClearlyFilterByTag"), object: nil, userInfo: ["tag": tag]
                )
            },
            onJumpToSource: { line in
                workspace.focusDocument(documentID)
                workspace.currentViewMode = .edit
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: .scrollEditorToLine, object: nil, userInfo: ["line": line]
                    )
                }
            },
            wikiFileNames: wikiFileNames,
            contentWidthEm: contentWidthEm,
            extraTopInset: 0,
            claimsFocus: isFocused,
            onActivate: { workspace.focusDocument(documentID) }
        )
    }

    private var wikiTargets: [WYSIWYGWikiTarget] {
        var seen = Set<String>()
        var out: [WYSIWYGWikiTarget] = []
        for index in workspace.activeVaultIndexes {
            for file in index.allFiles() {
                if seen.insert(file.path).inserted {
                    out.append(WYSIWYGWikiTarget(title: file.filename, path: file.path))
                }
            }
        }
        return out
    }

    private var tagTargets: [WYSIWYGTagTarget] {
        var bucket: [String: Int] = [:]
        for index in workspace.activeVaultIndexes {
            for entry in index.allTags() {
                bucket[entry.tag, default: 0] += entry.count
            }
        }
        return bucket
            .map { WYSIWYGTagTarget(name: $0.key, count: $0.value) }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    private var wikiFileNames: Set<String> {
        var names = Set<String>()
        for index in workspace.activeVaultIndexes {
            for file in index.allFiles() {
                names.insert(file.filename.lowercased())
                names.insert(file.path.lowercased())
                names.insert((file.path as NSString).deletingPathExtension.lowercased())
            }
        }
        return names
    }

    private func openMarkdownLink(_ href: String) {
        if let absoluteURL = URL(string: href), absoluteURL.scheme != nil {
            NSWorkspace.shared.open(absoluteURL)
            return
        }
        guard let currentFileURL = fileURL,
              let resolvedURL = URL(string: href, relativeTo: currentFileURL)?.absoluteURL else {
            return
        }
        if resolvedURL.isFileURL, workspace.openFile(at: resolvedURL) {
            return
        }
        NSWorkspace.shared.open(resolvedURL)
    }

    private func navigateToWikiLink(target: String, heading: String?) {
        for vaultIndex in workspace.activeVaultIndexes {
            guard let file = vaultIndex.resolveWikiLink(name: target) else { continue }
            let fileURL = vaultIndex.rootURL.appendingPathComponent(file.path)
            _ = workspace.openFile(at: fileURL)
            if let heading,
               let headingLine = vaultIndex.lineNumberForHeading(in: file.id, heading: heading) {
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: .scrollEditorToLine, object: nil, userInfo: ["line": headingLine]
                    )
                }
            }
            return
        }
    }
}
