import XCTest
@testable import WorkspaceCore

final class PageLayoutTests: XCTestCase {
    func testTheUserHidesItems() {
        var layout = PageLayout()
        XCTAssertEqual(layout.shownItems(in: .homeCards), PageSection.homeCards.items)
        layout[.cloneAddress] = false
        layout[.projects] = false
        layout[.projects] = false
        layout[.projects] = true
        XCTAssertEqual(layout.shownItems(in: .homeCards), [.gitHubProjects, .projects, .liveMap, .recentChanges, .diskSpace])
        // The settings still list a hidden item at its place.
        XCTAssertEqual(layout.items(in: .homeCards), PageSection.homeCards.items)
    }

    func testTheUserMovesItemsInTheirSection() {
        var layout = PageLayout()
        layout.move(.openOnMac, before: .fetch, in: .overviewButtons)
        layout.move(.push, before: nil, in: .overviewButtons)
        layout.move(.checkOutBranch, before: .newBranch, in: .worktreeButtons)
        layout.move(.fetch, before: .fetch, in: .overviewButtons)
        layout.move(.history, before: .fetch, in: .overviewButtons)
        XCTAssertEqual(layout.items(in: .overviewButtons), [.openOnMac, .fetch, .mainBranch, .folderSizes, .push])
        XCTAssertEqual(layout.items(in: .worktreeButtons), [.checkOutBranch, .newBranch, .checkOutPullRequest])
    }

    func testACardTakesThePlaceOfAnotherCard() {
        var layout = PageLayout()
        layout.move(.gitHubProjects, onto: .cloneAddress, in: .homeCards)
        XCTAssertEqual(layout.items(in: .homeCards), [.cloneAddress, .gitHubProjects, .projects, .liveMap, .recentChanges, .diskSpace])
        layout.move(.projects, onto: .gitHubProjects, in: .homeCards)
        layout.move(.liveMap, onto: .diskSpace, in: .homeCards)
        layout.move(.liveMap, onto: .liveMap, in: .homeCards)
        // A card of another page can be dropped here too.
        layout.move(.sandbox, onto: .projects, in: .homeCards)
        XCTAssertEqual(layout.items(in: .homeCards), [.cloneAddress, .projects, .gitHubProjects, .recentChanges, .diskSpace, .liveMap])
    }

    func testNarrowCardsShareARow() {
        XCTAssertEqual(PageLayout.rows(PageSection.overviewCards.items),
                       [[.tasks], [.history, .changedFiles], [.commands], [.sandbox], [.container, .network], [.branches], [.pullRequests]])
        XCTAssertEqual(PageLayout.rows([.history, .commands, .changedFiles, .network, .container]),
                       [[.history], [.commands], [.changedFiles, .network], [.container]])
        XCTAssertTrue(PageLayout.hasFixedWidth(.network, in: [.network, .container]))
        XCTAssertFalse(PageLayout.hasFixedWidth(.container, in: [.network, .container]))
        XCTAssertFalse(PageLayout.hasFixedWidth(.network, in: [.changedFiles, .network]))
        XCTAssertFalse(PageLayout.hasFixedWidth(.network, in: [.network]))
    }

    func testACardCollapsesAndExpands() {
        var layout = PageLayout()
        layout[isCollapsed: "tasks"] = true
        layout[isCollapsed: "worktrees"] = true
        layout[isCollapsed: "tasks"] = true
        XCTAssertTrue(layout[isCollapsed: "tasks"])
        layout[isCollapsed: "tasks"] = false
        XCTAssertFalse(layout[isCollapsed: "tasks"])
        XCTAssertTrue(layout[isCollapsed: "worktrees"])
        XCTAssertTrue(layout[.tasks], "a collapsed card is not hidden")
    }

    func testTheSettingsKeepTheLayout() throws {
        var settings = AppSettings.defaults
        settings.pageLayout[.sandbox] = false
        settings.pageLayout[isCollapsed: "history"] = true
        settings.pageLayout.move(.diskSpace, before: .gitHubProjects, in: .homeCards)
        let saved = try JSONDecoder().decode(AppSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(saved.pageLayout, settings.pageLayout)

        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8)).pageLayout, PageLayout())
        let newer = Data(#"{"pageLayout":{"hidden":["future","fetch"],"order":["future","push"]}}"#.utf8)
        let layout = try JSONDecoder().decode(AppSettings.self, from: newer).pageLayout
        XCTAssertEqual(layout.shownItems(in: .overviewButtons), [.push, .mainBranch, .folderSizes, .openOnMac])
    }

    func testEachItemHasItsOwnTitleAndOneSection() {
        XCTAssertEqual(Set(PageItem.allCases.map(\.title)).count, PageItem.allCases.count)
        // The switches without an order are not in a section.
        XCTAssertEqual(Set(PageItem.allCases).subtracting(PageSection.allCases.flatMap(\.items)), [.refresh, .updateAutomatically])
    }
}
