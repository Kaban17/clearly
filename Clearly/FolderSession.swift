import AppKit
import Combine
import ClearlyCore

struct FolderFile: Identifiable, Hashable {
    var id: URL { url }
    let url: URL
    let relativePath: String

    var filename: String { url.lastPathComponent }
    var parentQualifier: String? {
        let parent = (relativePath as NSString).deletingLastPathComponent
        return parent.isEmpty ? nil : parent
    }
}

/// App-wide open folder. One folder at a time — every document window shows
/// the same sidebar while a folder is open.
@MainActor
final class FolderSession: ObservableObject {
    static let shared = FolderSession()

    @Published private(set) var rootURL: URL?
    @Published private(set) var files: [FolderFile] = []

    var isOpen: Bool { rootURL != nil }

    private var accessing = false

    private init() {}

    func open(_ url: URL) {
        close()
        let url = url.standardizedFileURL
        if url.startAccessingSecurityScopedResource() {
            accessing = true
        }
        rootURL = url
        refresh()
    }

    func refresh() {
        guard let rootURL else {
            files = []
            return
        }
        files = FolderListing.markdownFiles(in: rootURL).map { file in
            FolderFile(
                url: file,
                relativePath: FolderListing.relativePath(for: file, in: rootURL)
            )
        }
    }

    func close() {
        if accessing, let rootURL {
            rootURL.stopAccessingSecurityScopedResource()
        }
        accessing = false
        rootURL = nil
        files = []
    }
}

enum FolderOpener {
    @MainActor
    static func present() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = true
        panel.message = "Choose a folder of markdown files."
        panel.prompt = "Open"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        open(url)
    }

    @MainActor
    static func open(_ url: URL) {
        FolderSession.shared.open(url)
        if NSDocumentController.shared.documents.isEmpty {
            if let first = FolderSession.shared.files.first {
                NSDocumentController.shared.openDocument(withContentsOf: first.url, display: true) { _, _, _ in }
            } else {
                _ = try? NSDocumentController.shared.openUntitledDocumentAndDisplay(true)
            }
        }
    }
}
