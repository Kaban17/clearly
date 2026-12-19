import Foundation
import Testing
@testable import ClearlyCore

struct SplitLayoutTests {
    @Test func initRefusesTheSameDocumentTwice() {
        let id = UUID()
        #expect(throws: SplitOpenError.sameDocument) {
            try SplitLayout(axis: .horizontal, leadingID: id, trailingID: id)
        }
    }

    @Test func initAcceptsTwoDocuments() throws {
        let a = UUID()
        let b = UUID()
        let layout = try SplitLayout(axis: .vertical, leadingID: a, trailingID: b)
        #expect(layout.axis == .vertical)
        #expect(layout.contains(a))
        #expect(layout.contains(b))
        #expect(layout.otherID(than: a) == b)
        #expect(layout.otherID(than: b) == a)
        #expect(layout.otherID(than: UUID()) == nil)
    }

    @Test func replacingFocusedSlotWithAThirdDocument() throws {
        let a = UUID()
        let b = UUID()
        let c = UUID()
        let layout = try SplitLayout(axis: .horizontal, leadingID: a, trailingID: b)
        let next = try layout.replacing(a, with: c).get()
        #expect(next.leadingID == c)
        #expect(next.trailingID == b)
    }

    @Test func replacingRefusesTheDocumentAlreadyInTheOtherPane() throws {
        let a = UUID()
        let b = UUID()
        let layout = try SplitLayout(axis: .horizontal, leadingID: a, trailingID: b)
        #expect(layout.replacing(a, with: b) == .failure(.sameDocument))
    }

    @Test func replacingUnknownIDIsANoOp() throws {
        let layout = try SplitLayout(axis: .horizontal, leadingID: UUID(), trailingID: UUID())
        let third = UUID()
        #expect(layout.replacing(third, with: UUID()) == .success(layout))
    }

    @Test func survivorAfterClosingAPane() throws {
        let a = UUID()
        let b = UUID()
        let layout = try SplitLayout(axis: .horizontal, leadingID: a, trailingID: b)
        #expect(layout.survivor(afterClosing: a) == b)
        #expect(layout.survivor(afterClosing: b) == a)
        #expect(layout.survivor(afterClosing: UUID()) == nil)
    }
}
