import SwiftUI
import ClearlyCore

struct FolderSidebar: View {
    @ObservedObject var session: FolderSession
    let currentFileURL: URL?
    let onOpen: (URL) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if session.files.isEmpty {
                emptyState
            } else {
                fileList
            }
        }
        .frame(width: 220)
        .background(.regularMaterial)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder")
                .foregroundStyle(.secondary)
            Text(session.rootURL?.lastPathComponent ?? "Folder")
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
            Spacer(minLength: 0)
            Button {
                session.close()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .help("Close Folder")
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
    }

    private var emptyState: some View {
        Text("No markdown files")
            .font(.system(size: 12))
            .foregroundStyle(.tertiary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var fileList: some View {
        List {
            ForEach(session.files) { file in
                let isCurrent = file.url.standardizedFileURL == currentFileURL?.standardizedFileURL
                Button {
                    onOpen(file.url)
                } label: {
                    HStack(spacing: 0) {
                        if let parent = file.parentQualifier {
                            Text("\(parent)/")
                                .foregroundStyle(.tertiary)
                        }
                        Text(file.filename)
                            .foregroundStyle(.primary)
                    }
                    .font(.system(size: 12))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .listRowSeparator(.hidden)
                .listRowBackground(isCurrent ? Color.accentColor.opacity(0.18) : Color.clear)
            }
        }
        .listStyle(.sidebar)
        .scrollContentBackground(.hidden)
    }
}
