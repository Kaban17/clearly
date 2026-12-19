import SwiftUI
import AppKit
import ClearlyCore

/// Per-document scene root: hosts one or two `DocumentPane`s. The primary
/// pane is the `DocumentGroup` document; an optional split pane is a second
/// file loaded beside or below it.
struct ContentView: View {
    @Binding var document: MarkdownDocument
    let fileURL: URL?

    @StateObject private var primaryModel: DocumentPaneModel
    @StateObject private var secondaryModel: DocumentPaneModel
    @StateObject private var split = SplitController()
    @ObservedObject private var folder = FolderSession.shared

    @State private var focusedPane: EditorPaneID = .primary
    @State private var primarySyncID: String = UUID().uuidString
    @State private var secondarySyncID: String = UUID().uuidString

    @AppStorage("editorFontSize") private var fontSize: Double = 12
    @AppStorage("previewFontFamily") private var previewFontFamily: String = "sanFrancisco"

    init(document: Binding<MarkdownDocument>, fileURL: URL?) {
        self._document = document
        self.fileURL = fileURL
        let text = document.wrappedValue.text
        _primaryModel = StateObject(wrappedValue: DocumentPaneModel(text: text))
        _secondaryModel = StateObject(wrappedValue: DocumentPaneModel(text: ""))
    }

    private var activeModel: DocumentPaneModel {
        (focusedPane == .secondary && split.isActive) ? secondaryModel : primaryModel
    }

    private var activeText: String {
        (focusedPane == .secondary && split.isActive) ? (split.state?.text ?? "") : document.text
    }

    private var activeFileURL: URL? {
        (focusedPane == .secondary && split.isActive) ? split.state?.fileURL : fileURL
    }

    var body: some View {
        HStack(spacing: 0) {
            if folder.isOpen {
                FolderSidebar(
                    session: folder,
                    currentFileURL: fileURL,
                    onOpen: openFolderFile
                )
                Divider()
            }
            Group {
                if let splitState = split.state {
                    splitStack(splitState)
                } else {
                    primaryPane(showsHeader: false)
                }
            }
        }
        .frame(
            minWidth: (split.isActive ? 900 : 600) + (folder.isOpen ? 220 : 0),
            minHeight: split.state?.axis == .vertical ? 520 : 360
        )
        .background(DocumentWindowSizer())
        .background(WindowBinder { split.hostWindow = $0 })
        .focusedSceneValue(\.findState, activeModel.findState)
        .focusedSceneValue(\.outlineState, activeModel.outlineState)
        .focusedSceneValue(\.viewMode, focusedViewModeBinding)
        .focusedSceneValue(\.exportPDFAction) { exportPDF() }
        .focusedSceneValue(\.exportRichTextAction) { exportRichText() }
        .focusedSceneValue(\.printDocumentAction) { printDocument() }
        .focusedSceneValue(\.splitActions, SplitActions(
            isSplit: split.isActive,
            open: { axis in openSplit(axis: axis) },
            close: { closeSplit() }
        ))
        .onChange(of: fileURL) { _, _ in
            primarySyncID = UUID().uuidString
        }
        .onReceive(NotificationCenter.default.publisher(for: .paneDidActivate)) { note in
            guard let id = note.userInfo?["positionSyncID"] as? String else { return }
            if id == secondarySyncID, split.isActive {
                focusedPane = .secondary
            } else if id == primarySyncID {
                focusedPane = .primary
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { note in
            guard let window = note.object as? NSWindow, window === split.hostWindow else { return }
            split.saveNow()
        }
    }

    @ViewBuilder
    private func splitStack(_ splitState: SplitDocumentState) -> some View {
        let primary = primaryPane(showsHeader: true)
            .frame(minWidth: 280, minHeight: 200)
        let secondary = secondaryPane(splitState)
            .frame(minWidth: 280, minHeight: 200)
        switch splitState.axis {
        case .horizontal:
            HSplitView {
                primary
                secondary
            }
        case .vertical:
            VSplitView {
                primary
                secondary
            }
        }
    }

    private func primaryPane(showsHeader: Bool) -> some View {
        DocumentPane(
            text: $document.text,
            fileURL: fileURL,
            positionSyncID: primarySyncID,
            model: primaryModel,
            headerTitle: showsHeader ? (fileURL?.lastPathComponent ?? "Untitled") : nil,
            isDirty: false,
            onClose: nil,
            onExternalApply: syncPrimaryDocumentMtime
        )
    }

    private func secondaryPane(_ splitState: SplitDocumentState) -> some View {
        DocumentPane(
            text: split.textBinding,
            fileURL: splitState.fileURL,
            positionSyncID: secondarySyncID,
            model: secondaryModel,
            headerTitle: splitState.fileURL.lastPathComponent,
            isDirty: splitState.isDirty,
            onClose: { closeSplit() },
            onExternalApply: nil
        )
    }

    private var focusedViewModeBinding: Binding<ViewMode> {
        Binding(
            get: { activeModel.viewMode },
            set: { activeModel.viewMode = $0 }
        )
    }

    // MARK: - Split

    private func openSplit(axis: SplitAxis) {
        if split.isActive {
            split.setAxis(axis)
            return
        }

        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.daringFireballMarkdown, .plainText]
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder.rootURL
        panel.message = "Choose a markdown file to open beside this one."
        guard panel.runModal() == .OK, let url = panel.url else { return }

        let alreadyOpen = NSDocumentController.shared.documents.compactMap(\.fileURL)
        do {
            try SplitOpen.validate(secondary: url, primary: fileURL, alreadyOpen: alreadyOpen)
        } catch SplitOpenError.sameAsPrimary {
            presentAlert("This file is already open in this window.")
            return
        } catch SplitOpenError.alreadyOpen {
            presentAlert("That file is already open in another window.")
            return
        } catch {
            return
        }

        do {
            let data = try Data(contentsOf: url)
            let text = String(decoding: data, as: UTF8.self)
            split.open(url: url, text: text, axis: axis)
            secondarySyncID = UUID().uuidString
            secondaryModel.viewMode = DocumentPaneModel(text: text).viewMode
            focusedPane = .secondary
        } catch {
            presentAlert("Couldn't open \(url.lastPathComponent).")
        }
    }

    private func openFolderFile(_ url: URL) {
        if let window = split.hostWindow ?? NSApp.keyWindow {
            DroppedFileOpener.open([url], droppedOn: window)
        } else {
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in }
        }
    }

    private func closeSplit() {
        split.close()
        focusedPane = .primary
        secondaryModel.findState.dismiss()
        secondaryModel.jumpToLineState.dismiss()
    }

    private func presentAlert(_ message: String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }

    private func syncPrimaryDocumentMtime(url: URL) {
        let target = url.standardizedFileURL
        guard let doc = NSDocumentController.shared.documents.first(where: { $0.fileURL?.standardizedFileURL == target }) else { return }
        if let mtime = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date {
            doc.fileModificationDate = mtime
        }
        let appliedText = document.text
        let clearIfUnchanged = {
            if document.text == appliedText {
                doc.updateChangeCount(.changeCleared)
            }
        }
        DispatchQueue.main.async(execute: clearIfUnchanged)
        guard !NSApplication.shared.isActive else { return }
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { _ in
            if let token { NotificationCenter.default.removeObserver(token) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: clearIfUnchanged)
        }
    }

    // MARK: - Export

    private func exportPDF() {
        PDFExporter().exportPDF(
            markdown: activeText,
            fontSize: CGFloat(fontSize),
            fontFamily: previewFontFamily,
            fileURL: activeFileURL
        )
    }

    private func exportRichText() {
        DocumentExporter.exportRichText(markdown: activeText, sourceURL: activeFileURL)
    }

    private func printDocument() {
        PDFExporter().printHTML(
            markdown: activeText,
            fontSize: CGFloat(fontSize),
            fontFamily: previewFontFamily,
            fileURL: activeFileURL
        )
    }
}

// MARK: - Window handle

private struct WindowBinder: NSViewRepresentable {
    var onWindow: (NSWindow?) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { onWindow(view.window) }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        DispatchQueue.main.async { onWindow(nsView.window) }
    }
}

// MARK: - Document window size memory

/// New `DocumentGroup` windows always open at the scene's `defaultSize`;
/// SwiftUI never adopts the user's last-used size. This remembers the size
/// after each manual resize and applies it to subsequently opened windows.
private struct DocumentWindowSizer: NSViewRepresentable {
    static let sizeKey = "lastDocumentWindowSize"

    final class Coordinator {
        weak var window: NSWindow?
        private var observer: NSObjectProtocol?

        func attach(to window: NSWindow) {
            guard self.window !== window else { return }
            self.window = window
            if let observer { NotificationCenter.default.removeObserver(observer) }
            // A ContentView is also created when adding a tab to an existing
            // window. Leave that host window's size alone.
            if (window.tabbedWindows?.count ?? 1) == 1 {
                applySavedSize(to: window)
            }
            // Registered after applying so the apply itself isn't re-saved.
            // didResize (not didEndLiveResize) so zoom and scripted resizes
            // are remembered too.
            observer = NotificationCenter.default.addObserver(
                forName: NSWindow.didResizeNotification, object: window, queue: .main
            ) { note in
                guard let window = note.object as? NSWindow,
                      !window.styleMask.contains(.fullScreen) else { return }
                UserDefaults.standard.set(
                    NSStringFromSize(window.frame.size),
                    forKey: DocumentWindowSizer.sizeKey
                )
            }
        }

        private func applySavedSize(to window: NSWindow) {
            guard let string = UserDefaults.standard.string(forKey: DocumentWindowSizer.sizeKey) else { return }
            var size = NSSizeFromString(string)
            guard size.width >= 600, size.height >= 360 else { return }
            if let screen = window.screen ?? NSScreen.main {
                size.width = min(size.width, screen.visibleFrame.width)
                size.height = min(size.height, screen.visibleFrame.height)
            }
            var frame = window.frame
            guard frame.size != size else { return }
            frame.origin.y += frame.height - size.height  // keep the top-left corner put
            frame.size = size
            window.setFrame(frame, display: true)
        }

        deinit {
            if let observer { NotificationCenter.default.removeObserver(observer) }
        }
    }

    final class TrackingView: NSView {
        var onWindow: ((NSWindow) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            onWindow?(window)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let view = TrackingView()
        view.onWindow = { [coordinator = context.coordinator] window in
            // Deferred a tick so SwiftUI finishes its own defaultSize frame
            // setup before we apply the remembered size over it.
            DispatchQueue.main.async { [weak window] in
                guard let window else { return }
                coordinator.attach(to: window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
