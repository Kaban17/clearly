import Foundation
import Testing
@testable import ClearlyCore

struct FolderListingTests {

    @Test func listsMarkdownInTheRootAndInSubfolders() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("Hello", to: root.appendingPathComponent("Note.md"))
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("journal"),
            withIntermediateDirectories: true
        )
        try write("Day 1", to: root.appendingPathComponent("journal/Day.md"))
        try write("plain", to: root.appendingPathComponent("readme.txt"))

        let files = FolderListing.markdownFiles(in: root)
        let names = Set(files.map(\.lastPathComponent))
        #expect(names == ["Note.md", "Day.md", "readme.txt"])
    }

    @Test func skipsGitAndHiddenEntries() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("keep", to: root.appendingPathComponent("Keep.md"))
        try write("secret", to: root.appendingPathComponent(".hidden.md"))
        let git = root.appendingPathComponent(".git")
        try FileManager.default.createDirectory(at: git, withIntermediateDirectories: true)
        try write("nope", to: git.appendingPathComponent("HEAD.md"))
        let modules = root.appendingPathComponent("node_modules")
        try FileManager.default.createDirectory(at: modules, withIntermediateDirectories: true)
        try write("pkg", to: modules.appendingPathComponent("pkg.md"))

        let files = FolderListing.markdownFiles(in: root)
        #expect(files.map(\.lastPathComponent) == ["Keep.md"])
    }

    @Test func relativePathStripsTheRootPrefix() throws {
        let root = URL(fileURLWithPath: "/notes/vault")
        let file = URL(fileURLWithPath: "/notes/vault/journal/Day.md")
        #expect(FolderListing.relativePath(for: file, in: root) == "journal/Day.md")
    }

    @Test func skipsNonMarkdownFiles() throws {
        let root = try makeFolder()
        defer { try? FileManager.default.removeItem(at: root) }

        try write("png", to: root.appendingPathComponent("pic.png"))
        try write("ok", to: root.appendingPathComponent("ok.md"))

        let files = FolderListing.markdownFiles(in: root)
        #expect(files.map(\.lastPathComponent) == ["ok.md"])
    }

    private func makeFolder() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("folder-listing-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func write(_ text: String, to url: URL) throws {
        try Data(text.utf8).write(to: url)
    }
}
