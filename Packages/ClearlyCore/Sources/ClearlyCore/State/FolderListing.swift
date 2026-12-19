import Foundation

/// Snapshot of markdown files under a user-chosen folder. No index, no
/// watching — just a sorted directory walk the Mac sidebar can render.
public enum FolderListing {
    public static let markdownExtensions: Set<String> = [
        "md", "markdown", "mdown", "mkd", "mkdn", "mdwn", "mdx", "txt"
    ]

    public static let skippedDirectoryNames: Set<String> = [
        ".git", "node_modules", ".build", "DerivedData"
    ]

    public static func markdownFiles(in root: URL, fileManager: FileManager = .default) -> [URL] {
        let root = root.standardizedFileURL
        guard let enumerator = fileManager.enumerator(
            at: root,
            includingPropertiesForKeys: [.isDirectoryKey, .isHiddenKey],
            options: [.skipsHiddenFiles]
        ) else { return [] }

        var files: [URL] = []
        while let item = enumerator.nextObject() as? URL {
            let url = item.standardizedFileURL
            let values = try? url.resourceValues(forKeys: [.isDirectoryKey])
            if values?.isDirectory == true {
                if skippedDirectoryNames.contains(url.lastPathComponent) {
                    enumerator.skipDescendants()
                }
                continue
            }
            let ext = url.pathExtension.lowercased()
            guard markdownExtensions.contains(ext) else { continue }
            files.append(url)
        }
        return files.sorted {
            $0.path.localizedStandardCompare($1.path) == .orderedAscending
        }
    }

    public static func relativePath(for file: URL, in root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let filePath = file.standardizedFileURL.path
        guard filePath.hasPrefix(rootPath) else { return file.lastPathComponent }
        var rel = String(filePath.dropFirst(rootPath.count))
        if rel.hasPrefix("/") { rel.removeFirst() }
        return rel.isEmpty ? file.lastPathComponent : rel
    }
}
