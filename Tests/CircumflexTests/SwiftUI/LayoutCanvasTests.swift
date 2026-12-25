import SwiftUI
import Testing
import UIKit
@testable import Circumflex

@Suite("The canvas in SwiftUI") @MainActor
struct LayoutCanvasTests {
    private static let page = PageLayout(size: CGSize(width: 300, height: 400), items: [
        .text(id: "text", frame: CGRect(x: 20, y: 20, width: 260, height: 360)),
        .picture(id: "picture", image: UIImage(), frame: CGRect(x: 100, y: 100, width: 80, height: 80),
                 runaround: Runaround(.box, outset: 0)),
    ], stories: [PageStory(id: "story", text: Sample.text(Sample.paragraphs(2)), frames: ["text"])])

    private let document = Document(page)

    private func moved(to x: CGFloat) -> PageLayout {
        var page = Self.page
        page["picture"]?.frame.origin.x = x
        return page
    }

    private func canvas(on stage: Stage) throws -> LayoutCanvasView { try #require(stage.find(LayoutCanvasView.self)) }

    @Test("Nothing is drawn over the page unless you ask for it")
    func quiet() throws {
        #expect(try canvas(on: Stage { LayoutCanvas(page: .constant(Self.page)) }).guides == [])
    }

    @Test("What's changed outside goes to the canvas, and doesn't come back")
    func changesIn() async throws {
        let stage = Stage { DocumentView(document: document) }, canvas = try canvas(on: stage)
        #expect(canvas.page == Self.page && canvas.selection == nil && canvas.tool == .items)
        #expect(canvas.guides == .overset && canvas.isEditable)

        document.canvasChanges = 0
        document.page = moved(to: 150)
        document.selection = "picture"
        document.tool = .link
        document.guides = .all
        document.isLocked = true
        await stage.update()
        #expect(canvas.page == moved(to: 150) && canvas.selection == "picture" && canvas.tool == .link && canvas.guides == .all)
        #expect(!canvas.isEditable)
        #expect(document.canvasChanges == 0)
    }

    @Test("What's changed by touch goes out once, and the text isn't set again on its account")
    func changesOut() async throws {
        let stage = Stage { DocumentView(document: document) }, canvas = try canvas(on: stage)
        await stage.update()
        for x in [110, 120, 130] as [CGFloat] {
            let (changes, reports) = (document.canvasChanges, document.reports)
            // This is what the canvas does when somebody moves something.
            canvas.page = moved(to: x)
            canvas.onPageChange?(canvas.page)
            canvas.selection = "picture"
            canvas.onSelectionChange?("picture")
            await stage.update()
            #expect(document.page == moved(to: x) && document.selection == "picture")
            #expect(document.canvasChanges == changes + 2 && document.reports == reports + 1)
        }
    }

    @Test("Where the text went is reported once to begin with, and once for each change after that")
    func reports() async throws {
        let stage = Stage { DocumentView(document: document) }
        await stage.update()
        #expect(document.reports == 1)
        document.page = moved(to: 40)
        await stage.update()
        #expect(document.reports == 2)
        document.guides = .all
        await stage.update()
        #expect(document.reports == 2)
    }

    /// Things that can change without any line being somewhere else.
    enum Change: CaseIterable { case otherWords, moreWords, tallerFrame, otherFrame }

    @Test("Everything an app could tell about the text is reported, even if no line moves", arguments: Change.allCases)
    func reports(_ change: Change) async {
        let lines = "Platform 12\nTrack 3\nCoach 7", frame = CGRect(x: 0, y: 0, width: 200, height: 40)
        document.page = PageLayout(size: Self.page.size,
                                   items: [.text(id: "text", frame: frame), .text(id: "other", frame: frame)],
                                   stories: [PageStory(id: "story", text: Sample.text(lines), frames: ["text"])])
        let stage = Stage { DocumentView(document: document) }
        await stage.update()
        #expect(document.reports == 1 && document.flow?.stories.first?.isOverset == true)
        switch change {
        case .otherWords: document.page.stories[0].text = Sample.text(lines.replacingOccurrences(of: "12", with: "21"))
        case .moreWords: document.page.stories[0].text = Sample.text(lines + "\nSeat 5")
        case .tallerFrame: document.page["text"]?.frame.size.height += 1
        case .otherFrame: document.page.stories[0].frames = ["other"]
        }
        await stage.update()
        #expect(document.reports == 2)
    }

    @Test("A page that's made anew each time isn't reported again, even if there's something in it that's never equal")
    func madeAnew() async {
        func made() -> PageLayout {
            var page = Self.page
            page.stories[0].text = NSAttributedString(string: "Some words", attributes: [.foregroundColor: UIColor { _ in .red }])
            return page
        }
        let stage = Stage {
            LayoutCanvas(page: .constant(made())).onFlowChange { _ in document.reports += 1 }
                .overlay { Text("\(document.reports)") }
        }
        for _ in 1...5 { await stage.update() }
        #expect(made() != made() && document.reports == 1)
    }

    @Test("What's reported last is how the text is now, even if a touch moves it just after something else did")
    func newestLast() async throws {
        let stage = Stage { DocumentView(document: document) }, canvas = try canvas(on: stage)
        await stage.update()
        document.page = moved(to: 40)
        stage.window.layoutIfNeeded()
        // iOS 18 hasn't told the canvas yet, and until it has, the app's page counts for more than a touch on the one before.
        if canvas.page != document.page { await stage.update() }
        canvas.page = moved(to: 150)
        canvas.onPageChange?(canvas.page)
        await stage.update()
        let reported = try #require(document.flow?.stories.first), shown = try #require(canvas.flow.stories.first)
        #expect(document.page == moved(to: 150))
        #expect(reported.lines.map(\.rect) == shown.lines.map(\.rect))
    }

    @Test("Without a binding for it, the selection is the canvas's own")
    func ownSelection() async throws {
        let stage = Stage { LayoutCanvas(page: Bindable(document).page) }, canvas = try canvas(on: stage)
        canvas.selection = "picture"
        canvas.onSelectionChange?("picture")
        document.page = moved(to: 40)
        await stage.update()
        #expect(canvas.selection == "picture")
    }

    @Test("It's as large as it's offered, and keeps the page's shape where it has the choice")
    func size() throws {
        func size(@ViewBuilder _ content: @escaping () -> some View) throws -> CGSize {
            try canvas(on: Stage { content() }).bounds.size
        }
        let view = LayoutCanvas(page: .constant(Self.page))
        #expect(try size { view } == CGSize(width: 600, height: 400))
        #expect(try size { view.fixedSize() } == CGSize(width: 300, height: 400))
        #expect(try size { ScrollView { view.frame(width: 150) } } == CGSize(width: 150, height: 200))
        #expect(try size { LayoutCanvas(page: .constant(PageLayout(size: .zero))).fixedSize() } == .zero)
    }

    @Test("A page of an impossible size takes no room and isn't reported again and again, and the next one is shown",
          arguments: [0, -5, .nan, .infinity, 1e300] as [CGFloat])
    func impossible(size: CGFloat) async throws {
        document.page.size = CGSize(width: size, height: size)
        let stage = Stage { ScrollView { DocumentView(document: document) } }, canvas = try canvas(on: stage)
        for _ in 1...5 { await stage.update() }
        #expect(document.reports == 1)
        #expect(canvas.bounds.size == CGSize(width: 600, height: 0))

        document.page.size = CGSize(width: 300, height: 150)
        await stage.update()
        #expect(canvas.page == document.page)
        #expect(canvas.bounds.size == CGSize(width: 600, height: 300))
    }

    /// What can happen in the middle of a drag.
    enum Interruption: CaseIterable { case otherTool, locked }

    @Test("When the app breaks off a drag, it gets the page back as it was before",
          arguments: Interruption.allCases, [false, true])
    func brokenOff(_ interruption: Interruption, isState: Bool) async throws {
        let stage = Stage { if isState { StateView(document: document) } else { DocumentView(document: document) } }
        await stage.update()
        let canvas = try canvas(on: stage)
        canvas.takeHold(at: [CGPoint(x: 140, y: 140).applying(canvas.pageTransform)])
        canvas.move(to: [CGPoint(x: 170, y: 160).applying(canvas.pageTransform)])
        await stage.update()
        #expect(document.page != Self.page && document.page == canvas.page)
        switch interruption {
        case .otherTool: document.tool = .link
        case .locked: document.isLocked = true
        }
        // The app hears of it as soon as its views have been updated.
        for _ in 1...2 { await stage.update() }
        #expect(canvas.page == Self.page && document.page == Self.page)
    }

    @Test("A finger that's still on a canvas that has gone makes no difference to the next page")
    func gone() async throws {
        let stage = Stage { DocumentView(document: document).id(document.number) }
        await stage.update()
        // UIKit keeps a view for as long as there's a touch on it.
        let touched = try canvas(on: stage)
        touched.takeHold(at: [CGPoint(x: 140, y: 140).applying(touched.pageTransform)])
        touched.move(to: [CGPoint(x: 170, y: 160).applying(touched.pageTransform)])
        await stage.update()
        (document.page, document.number) = (moved(to: 40), 2)
        await stage.update()
        #expect(try canvas(on: stage) !== touched)
        touched.move(to: [CGPoint(x: 200, y: 180).applying(touched.pageTransform)])
        touched.leaveOff()
        await stage.update()
        #expect(document.page == moved(to: 40))
    }

    @Test("What's undone on a canvas makes no difference to a page that it hasn't been given yet")
    func undoneTooLate() async throws {
        let stage = Stage { DocumentView(document: document) }
        await stage.update()
        let canvas = try canvas(on: stage), undoManager = try #require(canvas.undoManager)
        canvas.move("picture", by: CGVector(dx: 30, dy: 0))
        #expect(document.page == moved(to: 130) && undoManager.canUndo)
        document.page = PageLayout(size: Self.page.size)
        undoManager.undo()
        #expect(document.page == PageLayout(size: Self.page.size))
        await stage.update()
        #expect(document.page == PageLayout(size: Self.page.size) && canvas.page == document.page)
    }

    @Test("A page that the app makes anew each time can be changed, even if there's something in it that's never equal")
    func changesWhatIsMadeAnew() async throws {
        var place: CGFloat = 100
        func made() -> PageLayout {
            var page = moved(to: place)
            page.stories[0].text = NSAttributedString(string: "Some words", attributes: [.foregroundColor: UIColor { _ in .red }])
            return page
        }
        let stage = Stage { LayoutCanvas(page: Binding { made() } set: { place = $0["picture"]?.frame.minX ?? 0 }) }
        let canvas = try canvas(on: stage)
        for x in [110, 120, 130] as [CGFloat] {
            canvas.move("picture", by: CGVector(dx: 10, dy: 0))
            #expect(place == x)
            await stage.update()
        }
    }

    @Test("An app that turns a change down is still asked about the next one")
    func turnedDown() async throws {
        var asked: [CGFloat] = []
        let stage = Stage {
            LayoutCanvas(page: Binding { document.page } set: { page in
                let x = page["picture"]?.frame.minX ?? 0
                asked.append(x)
                if x >= 150 { document.page = page }
            })
        }
        let canvas = try canvas(on: stage)
        for dx in [10, 20, 30] as [CGFloat] { canvas.move("picture", by: CGVector(dx: dx, dy: 0)) }
        await stage.update()
        #expect(asked == [110, 130, 160] && document.page == moved(to: 160) && canvas.page == document.page)
    }

    @Test("Its undo manager is the one SwiftUI hands out")
    func undo() throws {
        var given: UndoManager?
        let stage = Stage { DocumentView(document: document).background { UndoReader { given = $0 } } }
        let undoManager = try canvas(on: stage).undoManager
        #expect(undoManager != nil && undoManager === given)
    }
}

@Observable @MainActor private final class Document {
    var page: PageLayout
    var selection: PageItem.ID?
    var tool = LayoutCanvasView.Tool.items
    var guides = LayoutCanvasView.Guides.overset
    var isLocked = false
    /// Which page it is, for the canvas's id.
    var number = 1
    /// How often the text was reported. The view shows it, so every report changes the view.
    var reports = 0
    /// What was reported last.
    @ObservationIgnored var flow: PageFlow?
    /// How often the canvas wrote to one of the bindings.
    @ObservationIgnored var canvasChanges = 0

    init(_ page: PageLayout) { self.page = page }
}

private struct DocumentView: View {
    let document: Document

    var body: some View {
        LayoutCanvas(page: Binding { document.page } set: { document.page = $0; document.canvasChanges += 1 },
                     selection: Binding { document.selection } set: { document.selection = $0; document.canvasChanges += 1 },
                     tool: document.tool)
            .guides(document.guides)
            .onFlowChange { (document.flow, document.reports) = ($0, document.reports + 1) }
            .disabled(document.isLocked)
            .overlay(alignment: .bottom) { Text("\(document.reports)") }
    }
}

/// The page is in the view's own state, and the document only hears of it.
private struct StateView: View {
    let document: Document
    @State private var page: PageLayout

    init(document: Document) {
        self.document = document
        _page = State(initialValue: document.page)
    }

    var body: some View {
        LayoutCanvas(page: $page, tool: document.tool)
            .disabled(document.isLocked)
            .onChange(of: page) { document.page = page }
    }
}

private struct UndoReader: View {
    let action: (UndoManager?) -> Void
    @Environment(\.undoManager) private var undoManager
    var body: some View { Color.clear.onAppear { action(undoManager) } }
}
