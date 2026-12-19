import SwiftUI
import AppKit
import ClearlyCore

enum EditorPaneID: Hashable {
    case primary
    case secondary
}

@MainActor
final class DocumentPaneModel: ObservableObject {
    let findState = FindState()
    let outlineState = OutlineState()
    let jumpToLineState = JumpToLineState()
    let statusBarState = StatusBarState()
    @Published var viewMode: ViewMode

    init(text: String) {
        let raw = UserDefaults.standard.string(forKey: "defaultViewMode") ?? "edit"
        let preferred = ViewMode(rawValue: raw) ?? .edit
        let isBlank = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        self.viewMode = (preferred == .preview && isBlank) ? .edit : preferred
    }
}

/// One editor/preview stack: find, jump-to-line, outline, bottom toolbar.
/// `ContentView` hosts one pane, or two when a split is open.
struct DocumentPane: View {
    @Binding var text: String
    let fileURL: URL?
    let positionSyncID: String
    @ObservedObject var model: DocumentPaneModel
    var headerTitle: String? = nil
    var isDirty: Bool = false
    var onClose: (() -> Void)? = nil
    var onExternalApply: ((URL) -> Void)? = nil

    @AppStorage("editorFontSize") private var fontSize: Double = 12
    @AppStorage("previewFontFamily") private var previewFontFamily: String = "sanFrancisco"
    @AppStorage("contentWidth") private var contentWidth: String = "off"
    @AppStorage("showLineNumbers") private var showLineNumbers: Bool = false
    @AppStorage("alwaysShowBottomToolbar") private var alwaysShowBottomToolbar: Bool = false

    @State private var isHoveringBottom: Bool = false

    private var shouldShowBottomToolbar: Bool {
        alwaysShowBottomToolbar || isHoveringBottom
    }

    private var contentWidthEm: CGFloat? {
        switch contentWidth {
        case "narrow": return 50
        case "medium": return 65
        case "wide": return 80
        default: return nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let headerTitle {
                paneHeader(title: headerTitle)
            }
            if model.findState.isVisible {
                FindBarView(findState: model.findState)
                Divider()
            }
            if model.jumpToLineState.isVisible {
                JumpToLineBar(state: model.jumpToLineState)
                Divider()
            }

            HStack(spacing: 0) {
                mainPane
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay(alignment: .bottom) {
                        ZStack(alignment: .bottom) {
                            BottomHoverTracker { hovering in
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    isHoveringBottom = hovering
                                }
                            }
                            .frame(height: 96)

                            if shouldShowBottomToolbar {
                                LinearGradient(
                                    stops: [
                                        .init(color: Theme.backgroundColorSwiftUI.opacity(0), location: 0),
                                        .init(color: Theme.backgroundColorSwiftUI.opacity(0.7), location: 0.55),
                                        .init(color: Theme.backgroundColorSwiftUI, location: 1)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .frame(height: 96)
                                .allowsHitTesting(false)
                                .transition(.opacity)

                                BottomToolbar(
                                    viewMode: $model.viewMode,
                                    statusBarState: model.statusBarState,
                                    outlineState: model.outlineState,
                                    fileURL: fileURL,
                                    documentText: { text }
                                )
                                .padding(.horizontal, 12)
                                .padding(.bottom, 6)
                                .transition(.opacity.combined(with: .move(edge: .bottom)))
                            }
                        }
                    }

                if model.outlineState.isVisible {
                    OutlineView(outlineState: model.outlineState, isEditorVisible: model.viewMode == .edit)
                        .frame(width: 240)
                }
            }
        }
        .onAppear {
            model.outlineState.parseHeadings(from: text)
            model.statusBarState.updateText(text)
        }
        .onChange(of: text) { _, newText in
            model.outlineState.parseHeadings(from: newText)
            model.statusBarState.updateText(newText)
        }
        .watchExternalChanges(fileURL: fileURL, text: $text) { url in
            onExternalApply?(url)
        }
    }

    private func paneHeader(title: String) -> some View {
        HStack(spacing: 8) {
            if isDirty {
                Circle()
                    .fill(Color.secondary)
                    .frame(width: 6, height: 6)
            }
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 16, height: 16)
                }
                .buttonStyle(.plain)
                .help("Close Split")
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(.regularMaterial)
        .overlay(alignment: .bottom) { Divider() }
    }

    @ViewBuilder
    private var mainPane: some View {
        ZStack {
            EditorView(
                text: $text,
                fontSize: CGFloat(fontSize),
                fileURL: fileURL,
                mode: model.viewMode,
                positionSyncID: positionSyncID,
                findState: model.findState,
                outlineState: model.outlineState,
                extraBottomInset: BottomToolbar.pillHeight + 24,
                showLineNumbers: showLineNumbers,
                jumpToLineState: model.jumpToLineState,
                statusBarState: model.statusBarState,
                contentWidthEm: contentWidthEm
            )
            .opacity(model.viewMode == .edit ? 1 : 0)
            .allowsHitTesting(model.viewMode == .edit)

            PreviewView(
                markdown: text,
                fontSize: CGFloat(fontSize) + 4,
                fontFamily: previewFontFamily,
                mode: model.viewMode,
                positionSyncID: positionSyncID,
                fileURL: fileURL,
                findState: model.findState,
                outlineState: model.outlineState,
                onTaskToggle: { line, checked in
                    toggleTask(line: line, checked: checked)
                },
                contentWidthEm: contentWidthEm
            )
            .opacity(model.viewMode == .preview ? 1 : 0)
            .allowsHitTesting(model.viewMode == .preview)
        }
    }

    private func toggleTask(line: Int, checked: Bool) {
        let lines = text.components(separatedBy: "\n")
        guard line > 0, line <= lines.count else { return }
        let original = lines[line - 1]
        let updated: String
        if checked {
            updated = original.replacingOccurrences(of: "[ ]", with: "[x]", options: [], range: original.range(of: "[ ]"))
        } else {
            updated = original.replacingOccurrences(of: "[x]", with: "[ ]", options: .caseInsensitive, range: original.range(of: "[x]", options: .caseInsensitive))
        }
        guard updated != original else { return }
        var newLines = lines
        newLines[line - 1] = updated
        text = newLines.joined(separator: "\n")
    }
}
