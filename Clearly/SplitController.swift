import AppKit
import Combine
import SwiftUI
import ClearlyCore

/// Owns the optional second document in a split window: security-scoped
/// access, dirty tracking, and debounced writes. The window's primary
/// document stays with `DocumentGroup`.
@MainActor
final class SplitController: ObservableObject {
    @Published var state: SplitDocumentState?
    weak var hostWindow: NSWindow?

    private var securityScopedURL: URL?
    private var saveTask: Task<Void, Never>?

    var isActive: Bool { state != nil }

    func open(url: URL, text: String, axis: SplitAxis) {
        closeWithoutSaving()
        if url.startAccessingSecurityScopedResource() {
            securityScopedURL = url
        }
        state = SplitDocumentState(fileURL: url, text: text, axis: axis)
    }

    func setAxis(_ axis: SplitAxis) {
        state?.axis = axis
    }

    var textBinding: Binding<String> {
        Binding(
            get: { self.state?.text ?? "" },
            set: { newValue in
                guard var current = self.state else { return }
                current.text = newValue
                self.state = current
                self.scheduleSave()
            }
        )
    }

    func scheduleSave() {
        saveTask?.cancel()
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            saveNow()
        }
    }

    @discardableResult
    func saveNow() -> Bool {
        saveTask?.cancel()
        saveTask = nil
        guard var current = state, current.isDirty else { return true }
        do {
            try Data(current.text.utf8).write(to: current.fileURL, options: .atomic)
            current.markSaved()
            state = current
            return true
        } catch {
            DiagnosticLog.log("split save failed: \(error.localizedDescription)")
            return false
        }
    }

    func close() {
        saveNow()
        closeWithoutSaving()
    }

    func closeWithoutSaving() {
        saveTask?.cancel()
        saveTask = nil
        if let url = securityScopedURL {
            url.stopAccessingSecurityScopedResource()
            securityScopedURL = nil
        }
        state = nil
    }
}
