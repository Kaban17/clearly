import Testing
@testable import ClearlyCore

struct VisibleTabSelectionTests {
    @Test func positionsMapLeftToRight() {
        #expect(VisibleTabSelection.index(visiblePosition: 1, tabCount: 4) == 0)
        #expect(VisibleTabSelection.index(visiblePosition: 4, tabCount: 4) == 3)
        #expect(VisibleTabSelection.index(visiblePosition: 9, tabCount: 9) == 8)
    }

    @Test func missingTabsAreNotSelected() {
        #expect(VisibleTabSelection.index(visiblePosition: 3, tabCount: 2) == nil)
        #expect(VisibleTabSelection.index(visiblePosition: 1, tabCount: 0) == nil)
        #expect(VisibleTabSelection.index(visiblePosition: 9, tabCount: 8) == nil)
    }

    @Test func onlyCommandDigitRangeIsValid() {
        #expect(VisibleTabSelection.index(visiblePosition: 0, tabCount: 3) == nil)
        #expect(VisibleTabSelection.index(visiblePosition: 10, tabCount: 12) == nil)
        #expect(VisibleTabSelection.index(visiblePosition: -1, tabCount: 3) == nil)
    }
}