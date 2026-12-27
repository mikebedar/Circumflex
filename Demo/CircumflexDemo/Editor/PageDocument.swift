import Circumflex
import SwiftUI

/// A page that's being worked on, and how it's being worked on.
@Observable
final class PageDocument {
    /// The page as the canvas has it. The canvas looks after undo for what's done to it by touch.
    var page: PageLayout
    var selection: PageItem.ID?
    var tool = LayoutCanvasView.Tool.items
    var guides: LayoutCanvasView.Guides
    var isEditingText = false
    /// What the page is printed on, unless it's white.
    let paper: UIImage?
    /// What moves on the page by itself, if anything does.
    let motion: Motion?
    var isMoving = false
    /// Whether words travel to their new places when something changes.
    let animatesChanges: Bool
    /// How many words of each story there's no room for. Stories that fit aren't in it.
    private(set) var oversetWords: [PageStory.ID: Int] = [:]

    @ObservationIgnored weak var undoManager: UndoManager?
    /// How long things have been moving, in seconds.
    @ObservationIgnored private var moment: TimeInterval = 0
    @ObservationIgnored private var isChangingContinuously = false
    /// Whether what's being changed continuously can be undone yet.
    @ObservationIgnored private var isNoted = false

    init(_ page: PageLayout, guides: LayoutCanvasView.Guides, paper: UIImage? = nil, motion: Motion? = nil,
         animatesChanges: Bool = false) {
        self.page = page
        self.guides = guides
        self.paper = paper
        self.motion = motion
        self.animatesChanges = animatesChanges
    }

    /// The page, for controls other than the canvas. What's changed through this can be undone.
    var edited: PageLayout {
        get { page }
        set {
            guard newValue != page else { return }
            if !isNoted { noteForUndo() }
            isNoted = isChangingContinuously
            page = newValue
        }
    }

    /// Makes everything that's changed from now on one thing to undo, until it's called again with `false`: a slider being
    /// dragged, or someone typing.
    func changeContinuously(_ isChanging: Bool) {
        isChangingContinuously = isChanging
        isNoted = false
    }

    private func noteForUndo() {
        let old = page
        undoManager?.registerUndo(withTarget: self) { document in
            document.noteForUndo()
            document.isNoted = false
            document.page = old
        }
    }

    // MARK: What moves

    /// Items that move by themselves, round and round.
    struct Motion {
        /// How long it takes until everything's back where it was, in seconds.
        let round: TimeInterval
        /// The items some part of the way around, from 0 to 1.
        let items: @Sendable (CGFloat) -> [PageItem]

        @concurrent func items(at time: TimeInterval) async -> [PageItem] { items(CGFloat(time / round)) }
    }

    /// Keeps things moving for as long as they should. The canvas does the rest: it sets the text around them wherever they are.
    func keepMoving() async {
        guard let motion, isMoving else { return }
        let clock = ContinuousClock(), start = clock.now, before = moment, frame = 1 / 30.0
        while !Task.isCancelled {
            // They're drawn away from the main thread, a little ahead of time.
            let due = ((clock.now - start) / .seconds(1) / frame + 1).rounded(.down) * frame
            let items = await motion.items(at: before + due)
            try? await clock.sleep(until: start + .seconds(due))
            guard !Task.isCancelled else { return }
            moment = before + due
            var next = page
            for item in items {
                guard let last = next[item.id] else { continue }
                var moved = item.labeled(last.picture?.image.accessibilityLabel)
                // What text does about it is up to the inspector, but for the shape, which can move as well.
                moved.runaround = last.runaround
                if let shape = item.runaround?.shape { moved.runaround?.shape = shape }
                next[item.id] = moved
            }
            page = next
        }
    }

    // MARK: What's selected

    var selectedItem: PageItem? { selection.flatMap { page[$0] } }
    /// The story in the selected frame.
    var selectedStory: PageStory? { selection.flatMap(page.story(in:)) }

    func deleteSelection() {
        guard let selection else { return }
        self.selection = nil
        edited.remove(selection)
    }

    func bringSelectionToFront() { if let selection { edited.bringToFront(selection) } }
    func sendSelectionToBack() { if let selection { edited.sendToBack(selection) } }

    // MARK: Adding

    func addTextFrame() {
        add(.text(frame: middle(width: 180, height: 120), insets: 10, runaround: Runaround(.box, outset: 10)))
    }

    func addPicture(_ image: UIImage, clippingPath: ClippingPath) {
        add(.picture(image: image, frame: middle(width: 130, height: 200), clippingPath: clippingPath))
    }

    /// Adds a picture from outside the app, with its middle at a place on the page. Whatever can be seen through is cut away.
    /// Any other picture is a box until it's given a clipping path.
    func add(_ picture: OwnPicture, at place: CGPoint? = nil) {
        let size = picture.image.size, scale = 240 / max(size.width, size.height, 1)
        var frame = middle(width: size.width * scale, height: size.height * scale)
        if let place { frame.origin = CGPoint(x: place.x - frame.width / 2, y: place.y - frame.height / 2) }
        add(.picture(image: picture.image, frame: frame, clippingPath: picture.canBeSeenThrough ? .alphaChannel() : nil))
    }

    /// Starts a story in a frame that has none.
    func addStory(to frame: PageItem.ID) {
        edited.stories.append(PageStory(text: .body("Write something here."), frames: [frame]))
    }

    private func add(_ item: PageItem) {
        edited[item.id] = item
        selection = item.id
        tool = .items
    }

    private func middle(width: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: (page.size.width - width) / 2, y: (page.size.height - height) / 2, width: width, height: height)
    }

    // MARK: Text that doesn't fit

    func note(_ flow: PageFlow) {
        var words: [PageStory.ID: Int] = [:]
        for story in flow.stories {
            words[story.id] = story.oversetText?.string.split(whereSeparator: \.isWhitespace).count
        }
        if words != oversetWords { oversetWords = words }
    }
}

/// Ways to the parts of a page that a control changes, for making bindings with.
///
/// Undo can take an item away while its inspector is still on the screen, so none of these fail when there isn't one.
extension PageLayout {
    subscript(textFrame id: PageItem.ID) -> PageItem.TextFrame {
        get { self[id]?.textFrame ?? PageItem.TextFrame() }
        set { self[id]?.textFrame = newValue }
    }

    subscript(picture id: PageItem.ID) -> PageItem.Picture {
        get { self[id]?.picture ?? PageItem.Picture(UIImage()) }
        set { self[id]?.picture = newValue }
    }

    subscript(runaround id: PageItem.ID) -> Runaround {
        get { self[id]?.runaround ?? Runaround(.box) }
        set { self[id]?.runaround = newValue }
    }

    subscript(hasRunaround id: PageItem.ID) -> Bool {
        get { self[id]?.runaround != nil }
        set {
            guard newValue != self[hasRunaround: id] else { return }
            let shape = self[id]?.picture == nil ? Runaround.Shape.box : .clippingPath
            self[id]?.runaround = newValue ? Runaround(shape) : nil
        }
    }

    subscript(story id: PageStory.ID) -> PageStory {
        get { stories.first { $0.id == id } ?? PageStory(id: id, text: NSAttributedString(), frames: []) }
        set { if let index = stories.firstIndex(where: { $0.id == id }) { stories[index] = newValue } }
    }
}
