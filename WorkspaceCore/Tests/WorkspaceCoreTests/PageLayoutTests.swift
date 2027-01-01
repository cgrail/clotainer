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

    private let frames: [PageItem: CGRect] = [
        .tasks: CGRect(x: 0, y: 0, width: 1012, height: 100),
        .history: CGRect(x: 0, y: 112, width: 600, height: 100), .changedFiles: CGRect(x: 612, y: 112, width: 400, height: 100),
        .sandbox: CGRect(x: 0, y: 224, width: 1012, height: 100), .pullRequests: CGRect(x: 0, y: 324, width: 1012, height: 0),
    ]

    private func drop(_ item: PageItem, x: CGFloat = 0, y: CGFloat) -> CardDrop? {
        PageLayout.drop(of: item, at: CGPoint(x: x, y: y), among: [.tasks, .history, .changedFiles, .sandbox, .pullRequests],
                        sharesRows: true, in: frames)
    }

    func testADraggedCardGoesBetweenTheRows() {
        XCTAssertEqual(drop(.sandbox, y: -50), .before(.tasks))
        XCTAssertEqual(drop(.sandbox, y: 90), .before(.history))
        XCTAssertEqual(drop(.sandbox, y: 108), .before(.history), "in the gap between two rows")
        XCTAssertEqual(drop(.tasks, y: 200), .before(.sandbox))
        XCTAssertEqual(drop(.tasks, y: 900), .after(.sandbox), "an empty card has no place")
        XCTAssertEqual(drop(.tasks, y: 10), .before(.history), "at its own place, the card stays")
        XCTAssertEqual(drop(.sandbox, y: 230), .after(.changedFiles))
        XCTAssertNil(PageLayout.drop(of: .tasks, at: .zero, among: [.tasks], sharesRows: true, in: frames))
        XCTAssertEqual(PageLayout.drop(of: .history, at: CGPoint(x: 0, y: 200), among: [.history, .changedFiles], sharesRows: false, in: frames),
                       .after(.changedFiles), "on Home, each card has its own row")
    }

    func testTheCardsOfARowChangeTheirSides() {
        XCTAssertEqual(drop(.changedFiles, x: 700, y: 120), .before(.sandbox), "the card stays at the right")
        XCTAssertEqual(drop(.changedFiles, x: 200, y: 120), .before(.history))
        XCTAssertEqual(drop(.history, x: 200, y: 200), .before(.changedFiles), "the card stays at the left")
        XCTAssertEqual(drop(.history, x: 900, y: 120), .before(.sandbox))
    }

    func testADropMovesTheCard() {
        var layout = PageLayout()
        layout.move(.diskSpace, to: .before(.cloneAddress), in: .homeCards)
        layout.move(.gitHubProjects, to: .after(.liveMap), in: .homeCards)
        XCTAssertEqual(layout.items(in: .homeCards), [.diskSpace, .cloneAddress, .projects, .liveMap, .gitHubProjects, .recentChanges])
        layout.move(.diskSpace, to: .after(.recentChanges), in: .homeCards)
        XCTAssertEqual(layout.items(in: .homeCards).last, .diskSpace)
        let items = layout.items(in: .homeCards)
        // A card of another page has no place here.
        layout.move(.sandbox, to: .before(.projects), in: .homeCards)
        layout.move(.projects, to: .before(.sandbox), in: .homeCards)
        XCTAssertEqual(layout.items(in: .homeCards), items)
    }

    func testADragNearTheEdgeScrollsThePage() {
        let visible = CGRect(x: 0, y: 200, width: 800, height: 600)
        XCTAssertEqual(PageLayout.scrollDirection(at: 210, in: visible), -1)
        XCTAssertEqual(PageLayout.scrollDirection(at: 500, in: visible), 0)
        XCTAssertEqual(PageLayout.scrollDirection(at: 790, in: visible), 1)
    }

    func testNarrowCardsShareARow() {
        XCTAssertEqual(PageLayout.rows(PageSection.overviewCards.items),
                       [[.tasks], [.history, .changedFiles], [.commands], [.sandbox], [.container, .network], [.branches], [.pullRequests]])
        XCTAssertEqual(PageLayout.rows([.history, .commands, .changedFiles, .network, .container]),
                       [[.history], [.commands], [.changedFiles, .network], [.container]])
        XCTAssertEqual(PageLayout.widths(of: [.network, .container], in: 1012, spacing: 12), [400, 600])
        XCTAssertEqual(PageLayout.widths(of: [.history, .changedFiles], in: 612, spacing: 12), [300, 300], "in a narrow window")
        XCTAssertEqual(PageLayout.widths(of: [.changedFiles, .network], in: 1012, spacing: 12), [500, 500])
        XCTAssertEqual(PageLayout.widths(of: [.network], in: 1012, spacing: 12), [1012])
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
