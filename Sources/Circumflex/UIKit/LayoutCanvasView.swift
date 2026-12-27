import SwiftUI

/// A page you can see, and rearrange with your fingers.
///
/// The page is drawn as large as fits the view, in the middle of it. Set ``page`` to change what's on it. When someone
/// moves, resizes, turns or links something, the text is set again as they do it and ``onPageChange`` is called with the
/// page as it is now. What they do can be undone with the view's `undoManager`.
///
/// Put it in a scroll view if it's larger than the screen or should zoom. It can be a document of many sheets then: only what's
/// on the screen or near it is drawn, as sharp as the screen can show it. Photographs can be as large as they come out of a
/// camera, because they're shown in no more pixels than that takes. For an image or a PDF of all of a page use
/// ``PageComposer/draw(_:in:)``.
public final class LayoutCanvasView: UIView {
    /// What a touch on the page does.
    public enum Tool: Hashable, Sendable, CaseIterable {
        /// Selects items, moves them, and resizes and turns the one that's selected.
        case items
        /// Links text frames: tap one, then the one its text should carry on in.
        case link
        /// Breaks a chain of text frames after the one you tap.
        case unlink
        /// Draws the clipping path of the selected picture, and moves its points.
        case clippingPath
    }

    /// Lines drawn over the page to show how it's put together. None of them are part of it, and none are there unless you ask
    /// for them.
    ///
    /// While text frames are being linked or unlinked, frames and links are shown whether you ask for them or not.
    public struct Guides: OptionSet, Hashable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }

        /// The edges of every item, and the columns and the shape of every text frame, in blue.
        public static let frames = Guides(rawValue: 1 << 0)
        /// The clipping path of every picture that has one, in green.
        public static let clippingPaths = Guides(rawValue: 1 << 1)
        /// The line that text keeps clear of around every item with a runaround, in magenta.
        public static let runarounds = Guides(rawValue: 1 << 2)
        /// An arrow from every text frame to the one its text carries on in.
        public static let links = Guides(rawValue: 1 << 3)
        /// A mark on the last frame of every story that doesn't fit.
        public static let overset = Guides(rawValue: 1 << 4)
        public static let all: Guides = [.frames, .clippingPaths, .runarounds, .links, .overset]
    }

    /// The page that's shown. Set it to change what's on it, whenever you like.
    ///
    /// Undo leaves such changes alone: it only takes back what someone has done by touch. To show another page call ``open(_:)``
    /// instead. Undo would put things from the last page on it otherwise.
    public var page: PageLayout {
        didSet {
            guard page != oldValue else { return }
            if page.size != oldValue.size { invalidateIntrinsicContentSize() }
            flow = composer.compose(page)
            setNeedsLayout()
            onFlowChange?(flow)
        }
    }
    /// Where the text on the page went.
    public private(set) var flow: PageFlow
    public var selection: PageItem.ID? { didSet { if selection != oldValue { setNeedsLayout() } } }
    public var tool = Tool.items { didSet { if tool != oldValue { startAfresh() } } }
    public var guides: Guides = [] { didSet { if guides != oldValue { setNeedsLayout() } } }
    /// What words travel by when they end up somewhere else, or `nil` for text that changes at once.
    ///
    /// Words that are new fade in then, and those that are gone fade out, whether it's your app that has changed the page or
    /// someone who's dragging something around on it. Lines keep up with what pushes them for as long as the same words are on
    /// them. Frames and pictures are where the page says at once, and so is the text on a page that you ``open(_:)``.
    ///
    /// For people who have Reduce Motion turned on, nothing travels, and words fade in where they belong.
    public var animatesChanges: Spring? { didSet { if animatesChanges != oldValue { setNeedsLayout() } } }
    /// The time that they travel by, if it isn't the time of day.
    var textTime: TimeInterval? { didSet { if textTime != oldValue { setNeedsLayout() } } }
    /// Whether touches change the page. When they don't, the view only shows it.
    public var isEditable = true { didSet { if isEditable != oldValue { startAfresh() } } }

    /// Called when someone changes the page by touch, many times over while they drag. Setting ``page`` doesn't call it.
    public var onPageChange: ((PageLayout) -> Void)?
    /// Called when someone selects something by touch. Setting ``selection`` doesn't call it.
    public var onSelectionChange: ((PageItem.ID?) -> Void)?
    /// Called whenever the text has been set again, whatever the reason.
    public var onFlowChange: ((PageFlow) -> Void)?

    private let composer = PageComposer()
    let pageView = PageView()
    let overlay = OverlayView()
    /// There while a picture's clipping path is being drawn.
    private(set) var editor: ClippingPathEditor?
    /// The picture it's over.
    private(set) var edited: PageItem.ID?

    let fingers = FingersRecognizer()
    let taps = UITapGestureRecognizer()
    private var pointer: HandlePointer?
    lazy var alignmentFeedback = UICanvasFeedbackGenerator(view: self)
    lazy var errorFeedback = UINotificationFeedbackGenerator(view: self)
    private(set) var steps = UndoSteps()
    private let surroundings = Surroundings()
    /// What there was to see of the canvas when it was last laid out.
    private var sight: Sight?

    /// What someone has hold of, if anything.
    var hold: Hold?
    /// Which side of the item its turning handle was on when they took hold. It stays there until they let go.
    var turnPlace: HandleLayout.TurnPlace?
    /// The page as it was before the change someone is in the middle of making.
    var before: PageLayout?
    /// The text frame that a link will start from.
    var source: PageItem.ID? { didSet { if source != oldValue { setNeedsLayout() } } }

    public init(page: PageLayout = PageLayout(size: .zero)) {
        self.page = page
        flow = composer.compose(page)
        super.init(frame: CGRect(origin: .zero, size: Self.paper(page.size)))
        hasOwnScale = false
        for view in [pageView, overlay] {
            view.isUserInteractionEnabled = false
            view.layer.anchorPoint = .zero
            addSubview(view)
        }
        surroundings.onChange = { [weak self] in self?.setNeedsLayout() }
        fingers.canHold = { [weak self] in self?.grip(at: $0) != nil }
        fingers.zoom = { [weak self] in self?.zoom ?? 1 }
        fingers.addTarget(self, action: #selector(followFingers))
        taps.addTarget(self, action: #selector(followTap))
        addGestureRecognizer(fingers)
        addGestureRecognizer(taps)
        pointer = HandlePointer(self)
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    deinit {
        MainActor.assumeIsolated { steps.forget() }
    }

    /// Shows another page.
    ///
    /// Nothing on it is selected, and what's been done to the page before can't be undone any more. As when you set ``page``,
    /// neither ``onPageChange`` nor ``onSelectionChange`` is called.
    public func open(_ page: PageLayout) {
        // Whatever fingers are doing is to the page before, which stays as it was last heard of.
        before = nil
        drop()
        removeEditor()
        source = nil
        selection = nil
        steps.forget()
        steps = UndoSteps()
        for case let view as TextFrameView in pageView.items { view.forgetChanges() }
        self.page = page
        // Even if it's the same page, there's something to show in place of the words that were on their way.
        setNeedsLayout()
    }

    public override var intrinsicContentSize: CGSize { Self.paper(page.size) }

    /// From the page's coordinates to the view's.
    public var pageTransform: CGAffineTransform {
        let paper = Self.paper(page.size)
        guard paper != .zero else { return .identity }
        let scale = min(bounds.width / paper.width, bounds.height / paper.height)
        return CGAffineTransform(a: scale, b: 0, c: 0, d: scale, tx: bounds.midX - paper.width * scale / 2,
                                 ty: bounds.midY - paper.height * scale / 2)
    }

    /// How many pixels of the screen there are to a point of the view.
    ///
    /// The view finds that out by itself, however far a scroll view it's in is zoomed. Set this if it's magnified in a way it
    /// can't know of, to the scale of the screen times how much it's magnified. Text is as sharp as that then, and handles are
    /// as large as they should be.
    public override var contentScaleFactor: CGFloat {
        didSet {
            hasOwnScale = true
            if contentScaleFactor != oldValue { setNeedsLayout() }
        }
    }
    /// Whether an app has set it. UIKit does too, as the view is made.
    private var hasOwnScale = false

    /// How many pixels of the screen there are to a point of it.
    private var screenScale: CGFloat { max(1, traitCollection.displayScale) }

    /// How much an app says the canvas is magnified, if it says so.
    private var ownZoom: CGFloat? {
        hasOwnScale && contentScaleFactor != screenScale ? contentScaleFactor / screenScale : nil
    }

    /// How much larger the canvas is on the screen than it is by itself. While it shrinks, that's how large it still is.
    var zoom: CGFloat {
        let zoom = ownZoom ?? max(layer.zoom.now, sight?.zoom ?? 0)
        return zoom > 0 && zoom.isFinite ? zoom : 1
    }

    /// A page's size, or zero if it isn't one that could be shown.
    private static func paper(_ size: CGSize) -> CGSize {
        [size.width, size.height].allSatisfy { $0 > 0.001 && $0 < 1e9 } ? size : .zero
    }

    /// How the page lies on the screen, or `nil` when there's nothing of it to see.
    var fit: PageFit? {
        let paper = Self.paper(page.size), transform = pageTransform
        guard paper != .zero, bounds.width > 0, bounds.height > 0 else { return nil }
        // Once a point of the screen is larger than the page, there's nothing left of it to see. But marks as large as that take
        // minutes to draw.
        let point = min(1 / (transform.a * zoom), max(paper.width, paper.height))
        let near = (sight?.near ?? []).map { $0.applying(transform.inverted()) }
        // Something above the canvas may make it smaller for a while. It isn't worth drawing everything again for that.
        let plain = screenScale * transform.a, wanted = plain * (ownZoom ?? sight?.lastingZoom ?? 1)
        let seen = near.map { $0.intersection(CGRect(origin: .zero, size: paper)) }.reduce(0) { $0 + $1.width * $1.height }
        // An app that says it's magnified more than it is gets a softer page, and not one that takes all the memory there is.
        let sharpest = max(plain, (PageFit.mostPixels / seen).squareRoot())
        return PageFit(transform: transform, point: point, hairline: point / screenScale, near: near,
                       seen: layer.part(within: 0).applying(transform.inverted()),
                       density: wanted > 0 ? min(wanted, sharpest) : plain, isChanging: sight?.isChanging ?? false)
    }

    public override func didMoveToSuperview() {
        super.didMoveToSuperview()
        lookAround()
    }

    public override func didMoveToWindow() {
        super.didMoveToWindow()
        lookAround()
    }

    /// Lets go of what was around the canvas before, now that it's somewhere else.
    private func lookAround() {
        surroundings.stop()
        setNeedsLayout()
    }

    public override var frame: CGRect {
        didSet { if frame.size != oldValue.size { followAnimation() } }
    }

    public override var bounds: CGRect {
        didSet { if bounds.size != oldValue.size { followAnimation() } }
    }

    /// Has the page change its size together with the view when that's animated, as SwiftUI does it for a keyboard.
    ///
    /// UIKit lays out what's in a view when the animation has already been set up. So the page would be at the end of it at once,
    /// while the view, and whatever an app has put behind it for paper, is still on its way. A page that nobody has seen yet has
    /// nowhere to come from, though.
    private func followAnimation() {
        if UIView.inheritedAnimationDuration > 0, sight != nil, !pageView.isHidden, fit != nil { placePage() }
    }

    private func placePage() {
        let transform = pageTransform
        for view in [pageView, overlay] {
            view.bounds.size = page.size
            view.center = CGPoint(x: transform.tx, y: transform.ty)
            view.transform = CGAffineTransform(scaleX: transform.a, y: transform.a)
        }
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        sight = surroundings.look(from: layer)
        let fit = fit
        for view in [pageView, overlay] { view.isHidden = fit == nil }
        if let fit {
            placePage()
            pageView.show(page, flow, contours: composer.contours, fit: fit)
            surroundings.isWaiting = pageView.isWaiting
            let isLinking = isEditable && (tool == .link || tool == .unlink)
            overlay.show(isLinking ? guides.union([.frames, .links]) : guides, marks(near: fit), page: page, flow,
                         contours: composer.contours, fit: fit)
        }
        showEditor()
    }

    private func marks(near fit: PageFit) -> OverlayView.Marks {
        var marks = OverlayView.Marks()
        marks.selection = handles
        marks.settled = hold?.lines ?? []
        if let source {
            marks.source = page[source]
            marks.targets = page.items.filter { item in
                var linked = page
                return fit.shows(item.extent) && (try? linked.link(source, to: item.id)) != nil
            }
        }
        return marks
    }

    /// Lays the clipping path editor over the selected picture, or takes it away when it isn't wanted.
    private func showEditor() {
        let item = isEditable && tool == .clippingPath && fit != nil ? selection.flatMap { page[$0] } : nil
        guard let item, let picture = item.picture, item.canBeShown else { return removeEditor() }
        if edited != item.id { removeEditor() }
        let editor = editor ?? addEditor(for: item.id)
        editor.frame = bounds
        // It keeps its points the same size on the screen, and zooming in on the canvas changes nothing else about it.
        editor.setNeedsLayout()
        (pageView[item.id] as? PictureView)?.showsWhole = true

        let rect = picture.imageRect(in: item.box.size), square = CGRect(x: 0, y: 0, width: 1, height: 1)
        let transform = CGAffineTransform(a: rect.width, b: 0, c: 0, d: rect.height, tx: rect.minX, ty: rect.minY)
            .concatenating(item.placement.toPage).concatenating(pageTransform)
        if editor.pictureTransform != transform { editor.pictureTransform = transform }
        let path: UnitPath? = switch picture.clippingPath {
        case .path(let drawn): drawn
        case .some(let traced): UnitPath(composer.contours.outline(traced, of: picture.image), in: square)
        case nil: nil
        }
        if editor.path != path { editor.path = path }
    }

    private func addEditor(for id: PageItem.ID) -> ClippingPathEditor {
        let editor = ClippingPathEditor(frame: bounds)
        editor.onChange = { [weak self] in self?.clip(id, to: $0, isFinished: $1) }
        addSubview(editor)
        self.editor = editor
        edited = id
        return editor
    }

    private func removeEditor() {
        guard let editor, let edited else { return }
        finishChange()
        editor.onChange = nil
        editor.removeFromSuperview()
        self.editor = nil
        self.edited = nil
        (pageView[edited] as? PictureView)?.showsWhole = false
    }
}
