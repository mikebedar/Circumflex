import UIKit
import simd

/// Draws the outline of one picture and lets you change it.
///
/// It lies over the whole canvas while the clipping path tool is in use, and belongs to ``LayoutCanvasView``, which tells it
/// where the picture is and puts what it draws on the page.
///
/// ``OutlinePen`` decides what touches mean. This passes them on, and shows what comes of it.
final class ClippingPathEditor: UIView {
    /// The outline being edited, in the picture's unit square. `nil` when the picture has none yet.
    ///
    /// Setting it to what it already is changes nothing, so it's safe to do while a finger is still moving.
    var path: UnitPath? {
        get { pen.path }
        set {
            let path = newValue?.elements.isEmpty == false ? newValue : nil
            guard path != pen.path else { return }
            pen = OutlinePen(path: path)
            // Whatever a finger was doing was to the old one.
            recognizer.isEnabled = false
            recognizer.isEnabled = true
            setNeedsLayout()
        }
    }
    /// From the picture's unit square to this view's coordinates.
    var pictureTransform = CGAffineTransform.identity { didSet { if pictureTransform != oldValue { setNeedsLayout() } } }
    /// Called as the outline changes. The flag is whether the change is finished, or a finger is still moving. The path is
    /// empty when the outline has been removed. When a touch is cancelled, it's called with the outline as it was before.
    var onChange: ((UnitPath, Bool) -> Void)?

    private(set) var pen = OutlinePen()
    /// Whether nothing has been touched yet, so it's worth saying how it's done.
    private var isNew = true
    /// Where the pointer or a hovering Pencil is, on the screen.
    private var hover: SIMD2<Double>?
    /// How many points on the screen there are to one of the view's, which is more than one when the canvas is zoomed.
    /// Everything is drawn and measured in the screen's, so lines stay thin and points stay big enough to touch.
    fileprivate private(set) var zoom = 1.0
    /// What the outline was last drawn from. While a line is being drawn neither changes, and what to dim takes a while to work
    /// out when there are a great many pieces.
    private var drawn: (outline: EditableOutline, screen: CGAffineTransform)?
    private var elements: [OutlinePen.Index: PointElement] = [:]

    private lazy var recognizer = PenGestureRecognizer(self)
    private let content = CALayer()
    private let dim = CAShapeLayer(), outlines = Line(width: 1), handles = Line(width: 1), points = Line(width: 1.5)
    private let selected = Line(width: 1.5), drawing = Line(width: 2), fading = Line(width: 2), sign = Line(width: 1.5)
    private let hintLabel = HintLabel(), removeButton = UIButton()

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isMultipleTouchEnabled = true
        // Gray shows on dark pictures as well as light ones.
        dim.fillColor = UIColor(white: 0.35, alpha: 0.6).cgColor
        content.sublayers = [dim, outlines, fading, drawing, handles, points, selected, sign]
        layer.addSublayer(content)

        var configuration = UIButton.Configuration.filled()
        configuration.title = String(localized: "Remove Outline")
        configuration.cornerStyle = .capsule
        configuration.buttonSize = .small
        configuration.baseBackgroundColor = HintLabel.color
        configuration.baseForegroundColor = .white
        removeButton.configuration = configuration
        removeButton.addAction(UIAction { [weak self] _ in self?.removeOutline() }, for: .touchUpInside)
        for view in [hintLabel, removeButton] { addSubview(view) }

        addGestureRecognizer(recognizer)
        addGestureRecognizer(UIHoverGestureRecognizer(target: self, action: #selector(hovered)))
        addInteraction(UIContextMenuInteraction(delegate: self))
        accessibilityContainerType = .semanticGroup
        accessibilityLabel = String(localized: "Clipping path")
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        measure()
        redraw()
    }

    /// Works out how much the view is zoomed, by any of the views it's in, and where on the screen the picture is.
    private func measure() {
        var top: UIView = self
        while let next = top.superview { top = next }
        let origin = convert(CGPoint.zero, to: top), right = convert(CGPoint(x: 1, y: 0), to: top)
        let scale = hypot(right.x - origin.x, right.y - origin.y)
        zoom = scale > 0 && scale.isFinite ? scale : 1
        pen.place(on: pictureTransform.concatenating(CGAffineTransform(scaleX: zoom, y: zoom)))
    }

    /// The part of the view that can be seen, on the screen.
    private var visible: CGRect {
        var rect = bounds.inset(by: safeAreaInsets), view: UIView = self
        while let next = view.superview {
            view = next
            if view.clipsToBounds || view is UIWindow { rect = rect.intersection(convert(view.bounds, from: view)) }
        }
        return (rect.isEmpty ? bounds : rect).applying(CGAffineTransform(scaleX: zoom, y: zoom))
    }

    // MARK: Touches

    /// Whether the touch is wanted. If it isn't, whatever is behind can have it.
    func touchDown(at place: CGPoint, time: TimeInterval, with tip: OutlinePen.Tip, mayDraw: Bool = true) -> Bool {
        measure()
        guard pen.touchDown(at: SIMD2(place) * zoom, time: time, with: tip, mayDraw: mayDraw) else { return false }
        (isNew, hover) = (false, nil)
        becomeFirstResponder()
        redraw()
        return true
    }

    /// `places` are all those the touch has been through since the last time, and `predicted` is where it's likely to go next.
    /// Drawing the line that far makes up for the time it takes to reach the screen.
    func touchMoved(through places: [CGPoint], predicted: [CGPoint] = []) {
        show(pen.touchMoved(through: places.map { SIMD2($0) * zoom }), predicted: predicted.map { SIMD2($0) * zoom })
    }

    /// Whether the touch did anything.
    @discardableResult
    func touchUp(at time: TimeInterval) -> Bool {
        if pen.effect != nil, !UIAccessibility.isReduceMotionEnabled { fadeLine() }
        let change = pen.touchUp(at: time)
        show(change)
        return change != .nothing
    }

    func touchCancelled() { show(pen.touchCancelled()) }

    @objc private func hovered(_ gesture: UIHoverGestureRecognizer) {
        hover(at: gesture.state == .began || gesture.state == .changed ? gesture.location(in: self) : nil)
    }

    /// Marks what's under the pointer, or under a Pencil held just over the screen. It's `nil` once there's none. While
    /// something is being moved or drawn, only that matters.
    func hover(at place: CGPoint?) {
        guard !pen.isDragging else { return }
        measure()
        hover = place.map { SIMD2($0) * zoom }
        redraw()
    }

    private func show(_ change: OutlinePen.Change, predicted: [SIMD2<Double>] = []) {
        if change != .nothing { redraw(predicted: predicted) }
        if case .outline(let isFinished) = change { onChange?(pen.path ?? UnitPath(), isFinished) }
    }

    // MARK: Keys, menus and VoiceOver

    override var canBecomeFirstResponder: Bool { true }

    /// Which way each arrow key moves things.
    private static let arrows = [UIKeyCommand.inputUpArrow: SIMD2(0.0, -1), UIKeyCommand.inputDownArrow: SIMD2(0, 1),
                                 UIKeyCommand.inputLeftArrow: SIMD2(-1, 0), UIKeyCommand.inputRightArrow: SIMD2(1, 0)]

    override var keyCommands: [UIKeyCommand]? {
        var commands: [UIKeyCommand] = []
        if pen.selection != nil {
            commands += ["\u{8}", UIKeyCommand.inputDelete].map {
                UIKeyCommand(input: $0, modifierFlags: [], action: #selector(removeSelection))
            }
        }
        if !pen.outline.isEmpty {
            for arrow in Self.arrows.keys.sorted() {
                for modifiers in [[], .shift] as [UIKeyModifierFlags] {
                    commands.append(UIKeyCommand(input: arrow, modifierFlags: modifiers, action: #selector(nudge)))
                }
            }
        }
        for command in commands { command.wantsPriorityOverSystemBehavior = true }
        return commands
    }

    @objc private func removeSelection() {
        if let selection = pen.selection { show(pen.removePoint(selection)) }
    }

    /// Moves the selected point, or all of the outline if there isn't one, by a point or by ten.
    @objc private func nudge(_ command: UIKeyCommand) {
        guard let way = command.input.flatMap({ Self.arrows[$0] }) else { return }
        show(pen.move(pen.selection, by: way * (command.modifierFlags.contains(.shift) ? 10 : 1)))
    }

    func removeOutline() { show(pen.removeAll()) }

    /// Something that can be done to a point, from its menu or with VoiceOver.
    fileprivate struct Deed {
        let title: String
        var image = ""
        var isDestructive = false
        let change: (inout OutlinePen) -> OutlinePen.Change
    }

    fileprivate func deeds(for index: OutlinePen.Index) -> [Deed] {
        let (title, image) = pen.outline[index].isSmooth ? (String(localized: "Make Corner"), "square")
            : (String(localized: "Make Smooth"), "circle")
        return [Deed(title: title, image: image) { $0.switchCorner(index) },
                Deed(title: String(localized: "Delete Point"), image: "trash", isDestructive: true) { $0.removePoint(index) }]
    }

    fileprivate func moves(of index: OutlinePen.Index) -> [Deed] {
        let ways = [(String(localized: "Move Left"), SIMD2(-10.0, 0)), (String(localized: "Move Right"), SIMD2(10.0, 0)),
                    (String(localized: "Move Up"), SIMD2(0, -10.0)), (String(localized: "Move Down"), SIMD2(0, 10.0))]
        return ways.map { title, way in Deed(title: title) { $0.move(index, by: way) } }
    }

    /// Does something to a point, unless the point has gone since that was offered. Returns whether it's still there.
    @discardableResult
    fileprivate func perform(_ deed: Deed, on index: OutlinePen.Index) -> Bool {
        guard pen.shown.contains(index) else { return false }
        show(deed.change(&pen))
        return true
    }

    fileprivate func select(_ index: OutlinePen.Index) {
        pen.select(index)
        redraw()
    }

    override var accessibilityElements: [Any]? {
        get {
            // The same points keep the same elements, or VoiceOver would lose its place whenever anything moved.
            elements = Dictionary(uniqueKeysWithValues: pen.shown.map { ($0, elements[$0] ?? PointElement($0, in: self)) })
            let shown = pen.shown.sorted { ($0.loop, $0.point) < ($1.loop, $1.point) }.compactMap { elements[$0] }
            return [hintLabel, removeButton].filter { !$0.isHidden } + shown
        }
        set {}
    }

    // MARK: Drawing

    private func redraw(predicted: [SIMD2<Double>] = []) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        content.transform = CATransform3DMakeScale(1 / zoom, 1 / zoom, 1)
        content.sharpen(for: max(1, traitCollection.displayScale))

        var screen = pen.screen
        let picture = CGPath(rect: .unit, transform: &screen)
        if drawn?.outline != pen.outline || drawn?.screen != screen {
            drawn = (pen.outline, screen)
            let outline = pen.outline.isEmpty ? nil : pen.outline.path.cgPath(in: .unit).copy(using: &screen)
            dim.path = outline.map { picture.subtracting($0, using: .winding) }
            outlines.show(outline)
        }
        let under = hover.flatMap { pen.grip(at: $0, with: .fine) }
        showPoints(marking: under)

        let effect = pen.effect, line = effect == nil ? [] : pen.line + predicted, color = effect == .cut ? UIColor.cut : .keep
        drawing.show(line.isEmpty ? nil : .line(through: line), in: color, fill: color.withAlphaComponent(0.2))
        if let effect, let start = line.first {
            // Above the finger, or nobody would see it.
            showSign(effect, at: start - SIMD2(0, 38))
        } else if let hover, case .paper(let effect) = under {
            showSign(effect, at: hover + SIMD2(16, -16))
        } else {
            sign.show(nil)
        }
        showHint(effect, beside: picture.boundingBoxOfPath)
    }

    private func showPoints(marking grip: OutlinePen.Grip?) {
        let marks = CGMutablePath(), chosen = CGMutablePath(), stems = CGMutablePath()
        for index in pen.shown where index != pen.selection { marks.addPath(mark(index, size: 8)) }
        if let selection = pen.selection {
            for handle in EditableOutline.Handle.allCases {
                guard let place = pen.handlePlace(handle, of: selection) else { continue }
                stems.addPath(.line(through: [pen.outline[selection].position.applying(pen.screen), place]))
                chosen.addPath(.dot(at: place, size: 7))
            }
            chosen.addPath(mark(selection, size: 11))
        }
        // What the pointer is over grows, or a point turns up where one would be added.
        switch grip {
        case .point(let index): marks.addPath(mark(index, size: 11))
        case .side(let place):
            marks.addPath(.dot(at: pen.outline.side(from: place.side).point(at: place.along).applying(pen.screen), size: 8))
        case .handle(let handle, let index):
            if let place = pen.handlePlace(handle, of: index) { chosen.addPath(.dot(at: place, size: 10)) }
        case .paper, nil: break
        }
        handles.show(stems)
        points.show(marks, fill: .white)
        selected.show(chosen, in: .white, fill: .keep, edge: .keep)
    }

    /// A square for a corner, or a circle for a point that's smooth.
    private func mark(_ index: OutlinePen.Index, size: Double) -> CGPath {
        let point = pen.outline[index], place = point.position.applying(pen.screen)
        return point.isSmooth ? .dot(at: place, size: size) : .square(at: place, size: size)
    }

    /// Shows whether what's being drawn will be added or cut out. Before there's an outline there's nothing to tell apart.
    private func showSign(_ effect: EditableOutline.Effect, at place: SIMD2<Double>) {
        guard !pen.outline.isEmpty else { return sign.show(nil) }
        let place = room(for: CGSize(width: 20, height: 20), nearest: place), path = CGMutablePath()
        path.addPath(.dot(at: place, size: 20))
        path.addPath(.line(through: [place - SIMD2(5, 0), place + SIMD2(5, 0)]))
        if effect == .add { path.addPath(.line(through: [place - SIMD2(0, 5), place + SIMD2(0, 5)])) }
        sign.show(path, in: .white, fill: effect == .cut ? .cut : .keep, edge: .black.withAlphaComponent(0.35))
    }

    private func fadeLine() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        fading.copy(drawing)
        fading.opacity = 0
        CATransaction.commit()
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.duration = 0.25
        fading.add(fade, forKey: "fade")
    }

    /// Says what to do, or what's being done, above the picture, where a hand doesn't cover it. The button that takes the outline
    /// away is below. Where there's no room for one, it's as near to there as can be seen.
    private func showHint(_ effect: EditableOutline.Effect?, beside picture: CGRect) {
        let hint: String? = switch (pen.outline.isEmpty ? nil : effect, pen.hint) {
        case (.add, _): String(localized: "Adding to the outline")
        case (.cut, _): String(localized: "Cutting out of the outline")
        case (_, .start): String(localized: "Draw around the part to keep")
        case (_, .comeRound): String(localized: "Go all the way around, back to where you started")
        case (_, .nothingLeft): String(localized: "That would leave nothing. To start again, remove the outline.")
        case (_, nil): isNew ? String(localized: "Drag a point to adjust. Draw outside to add, or inside to cut out.") : nil
        }
        hintLabel.isHidden = hint == nil
        hintLabel.text = hint
        hintLabel.backgroundColor = pen.outline.isEmpty || effect == nil ? HintLabel.color : effect == .cut ? .cut : .keep
        removeButton.isHidden = pen.outline.isEmpty

        for view in [hintLabel, removeButton] where !view.isHidden {
            let size = view.sizeThatFits(visible.insetBy(dx: 8, dy: 8).size), offset = size.height / 2 + 8
            let middle = view === hintLabel ? picture.minY - offset : picture.maxY + offset
            view.bounds.size = size
            view.center = (room(for: size, nearest: SIMD2(picture.midX, middle)) / zoom).cgPoint
            view.transform = CGAffineTransform(scaleX: 1 / zoom, y: 1 / zoom)
        }
    }

    /// The nearest that the middle of something this size can be to a place, if all of it is to be seen.
    private func room(for size: CGSize, nearest place: SIMD2<Double>) -> SIMD2<Double> {
        let edges = visible, reach = SIMD2<Double>(size.width, size.height) / 2 + 8
        let least = SIMD2<Double>(edges.minX, edges.minY) + reach, most = SIMD2<Double>(edges.maxX, edges.maxY) - reach
        return simd_clamp(place, least, simd_max(least, most))
    }
}

extension ClippingPathEditor: UIContextMenuInteractionDelegate {
    func contextMenuInteraction(_ interaction: UIContextMenuInteraction,
                                configurationForMenuAtLocation location: CGPoint) -> UIContextMenuConfiguration? {
        guard case .point(let index) = pen.grip(at: SIMD2(location) * zoom, with: .finger) else { return nil }
        let identifier = IndexPath(item: index.point, section: index.loop) as NSIndexPath
        return UIContextMenuConfiguration(identifier: identifier, previewProvider: nil) { [weak self] _ in
            guard let self, pen.shown.contains(index) else { return nil }
            select(index)
            return UIMenu(children: deeds(for: index).map { deed in
                let attributes: UIMenuElement.Attributes = deed.isDestructive ? .destructive : []
                return UIAction(title: deed.title, image: UIImage(systemName: deed.image), attributes: attributes) { _ in
                    self.perform(deed, on: index)
                }
            })
        }
    }

    /// Lifts only the point off the page, and not everything that's drawn.
    func contextMenuInteraction(_ interaction: UIContextMenuInteraction, configuration: UIContextMenuConfiguration,
                                highlightPreviewForItemWithIdentifier identifier: any NSCopying) -> UITargetedPreview? {
        guard window != nil, let path = identifier as? NSIndexPath else { return nil }
        let index = OutlinePen.Index(loop: path.section, point: path.item)
        guard pen.shown.contains(index) else { return nil }
        let size = 30 / zoom, dot = UIView(frame: CGRect(x: 0, y: 0, width: size, height: size)), mark = Line(width: 2 / zoom)
        mark.show(.dot(at: SIMD2(size / 2, size / 2), size: size / 2), fill: .white)
        dot.layer.addSublayer(mark)
        let parameters = UIPreviewParameters()
        parameters.backgroundColor = .clear
        let center = pen.outline[index].position.applying(pictureTransform).cgPoint
        return UITargetedPreview(view: dot, parameters: parameters, target: UIPreviewTarget(container: self, center: center))
    }
}

/// Follows a finger, an Apple Pencil or a pointer, and tells the editor where it goes.
///
/// It only claims a touch once it moves, so two fingers can still zoom a scroll view that the canvas is in. The scroll view
/// waits to find out.
private final class PenGestureRecognizer: UIGestureRecognizer {
    private weak var editor: ClippingPathEditor?
    private var followed: UITouch?

    init(_ editor: ClippingPathEditor) {
        self.editor = editor
        super.init(target: nil, action: nil)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let editor else { return }
        for touch in touches {
            if touch.view !== view || event.buttonMask.contains(.secondary) {
                // It's for the button, or for a menu.
                ignore(touch, for: event)
            } else if let followed, followed.type == .pencil || touch.type != .pencil {
                // Two fingers are for zooming, unless the first is moving something already. Next to a Pencil, it's a hand
                // resting on the screen.
                if followed.type == .pencil || editor.pen.isDragging { ignore(touch, for: event) } else { stop() }
            } else {
                follow(touch, for: editor)
            }
        }
    }

    /// Follows a new touch. If that's a Pencil, it takes over from the hand that got there first.
    private func follow(_ touch: UITouch, for editor: ClippingPathEditor) {
        if followed != nil { editor.touchCancelled() }
        followed = touch
        let tip = touch.type == .pencil || touch.type == .indirectPointer ? OutlinePen.Tip.fine : .finger
        let isWanted = editor.touchDown(at: touch.preciseLocation(in: editor), time: touch.timestamp, with: tip,
                                        mayDraw: tip == .fine || !UIPencilInteraction.prefersPencilOnlyDrawing)
        if !isWanted { stop() }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let editor, let followed, touches.contains(followed) else { return }
        let predicted = event.predictedTouches(for: followed) ?? []
        editor.touchMoved(through: places(of: followed, in: event), predicted: predicted.map { $0.preciseLocation(in: editor) })
        if editor.pen.isDragging { state = state == .possible ? .began : .changed }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let editor, let followed, touches.contains(followed) else { return }
        // A finger shifts a little as it's lifted, which mustn't turn a tap into a drag.
        if editor.pen.isDragging { editor.touchMoved(through: places(of: followed, in: event)) }
        self.followed = nil
        let isUsed = editor.touchUp(at: followed.timestamp)
        state = state != .possible || isUsed ? .ended : .failed
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        if let followed, touches.contains(followed) { stop() }
    }

    override func reset() {
        // Something else took the touch.
        if followed != nil { editor?.touchCancelled() }
        followed = nil
    }

    private func stop() {
        followed = nil
        editor?.touchCancelled()
        state = state == .possible ? .failed : .cancelled
    }

    /// Everywhere the touch has been since the last time, which is more places than the screen is drawn.
    private func places(of touch: UITouch, in event: UIEvent) -> [CGPoint] {
        (event.coalescedTouches(for: touch) ?? [touch]).map { $0.preciseLocation(in: editor) }
    }

    override func shouldBeRequiredToFail(by other: UIGestureRecognizer) -> Bool {
        guard let view, let outer = other.view, outer !== view, view.isDescendant(of: outer) else { return false }
        return other is UIPanGestureRecognizer || other is UIPinchGestureRecognizer
    }
}

/// A line with an edge in a contrasting color, so that it can be seen on any picture.
private final class Line: CAShapeLayer {
    private let line = CAShapeLayer()

    init(width: Double) {
        super.init()
        addSublayer(line)
        (fillColor, line.fillColor) = (nil, nil)
        (lineWidth, line.lineWidth) = (width + 2, width)
        for layer in [self, line] { (layer.lineJoin, layer.lineCap) = (.round, .round) }
    }

    override init(layer: Any) { super.init(layer: layer) }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func show(_ path: CGPath?, in color: UIColor = .keep, fill: UIColor? = nil, edge: UIColor = .white) {
        (self.path, line.path) = (path, path)
        (strokeColor, line.strokeColor, line.fillColor) = (edge.cgColor, color.cgColor, fill?.cgColor)
    }

    func copy(_ other: Line) {
        (path, line.path) = (other.path, other.line.path)
        (strokeColor, line.strokeColor, line.fillColor) = (other.strokeColor, other.line.strokeColor, other.line.fillColor)
    }
}

private final class HintLabel: UILabel {
    static let color = UIColor(white: 0.1, alpha: 0.85)
    private static let insets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)

    override init(frame: CGRect) {
        super.init(frame: frame)
        font = .preferredFont(forTextStyle: .subheadline)
        adjustsFontForContentSizeCategory = true
        textColor = .white
        textAlignment = .center
        numberOfLines = 0
        layer.cornerCurve = .continuous
        layer.masksToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = min(bounds.height / 2, 16)
    }

    override func drawText(in rect: CGRect) { super.drawText(in: rect.inset(by: Self.insets)) }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        let insets = Self.insets, across = insets.left + insets.right, down = insets.top + insets.bottom
        let text = super.sizeThatFits(CGSize(width: size.width - across, height: size.height - down))
        return CGSize(width: ceil(min(text.width + across, size.width)), height: ceil(text.height + down))
    }
}

/// A point of the outline, as VoiceOver sees it.
private final class PointElement: UIAccessibilityElement {
    private weak var editor: ClippingPathEditor?
    private let index: OutlinePen.Index

    init(_ index: OutlinePen.Index, in editor: ClippingPathEditor) {
        self.index = index
        self.editor = editor
        super.init(accessibilityContainer: editor)
    }

    /// The editor and the point, unless the point has gone.
    private var current: (editor: ClippingPathEditor, point: EditableOutline.Point)? {
        guard let editor, editor.pen.shown.contains(index) else { return nil }
        return (editor, editor.pen.outline[index])
    }

    override var accessibilityFrameInContainerSpace: CGRect {
        get {
            guard let (editor, point) = current else { return .null }
            let place = point.position.applying(editor.pictureTransform).cgPoint, size = 44 / editor.zoom
            return CGRect(x: place.x - size / 2, y: place.y - size / 2, width: size, height: size)
        }
        set {}
    }

    override var accessibilityLabel: String? {
        get {
            guard let (editor, point) = current else { return nil }
            let number = editor.pen.outline.loops.count > 1 ? "\(index.loop + 1).\(index.point + 1)" : "\(index.point + 1)"
            return point.isSmooth ? String(localized: "Smooth point \(number)") : String(localized: "Corner \(number)")
        }
        set {}
    }

    /// How far across and down the picture it is.
    override var accessibilityValue: String? {
        get {
            guard let place = current?.point.position else { return nil }
            func percent(_ share: Double) -> String { min(max(share, -10), 10).formatted(.percent.precision(.fractionLength(0))) }
            return String(localized: "\(percent(place.x)) across, \(percent(place.y)) down")
        }
        set {}
    }

    override var accessibilityTraits: UIAccessibilityTraits {
        get { editor?.pen.selection == index ? [.button, .selected] : .button }
        set {}
    }

    override var accessibilityCustomActions: [UIAccessibilityCustomAction]? {
        get {
            guard let editor = current?.editor else { return nil }
            return (editor.moves(of: index) + editor.deeds(for: index)).map { deed in
                UIAccessibilityCustomAction(name: deed.title) { [weak self] _ in
                    guard let self, self.editor?.perform(deed, on: index) == true else { return false }
                    UIAccessibility.post(notification: .layoutChanged, argument: current == nil ? nil : self)
                    return true
                }
            }
        }
        set {}
    }

    override func accessibilityActivate() -> Bool {
        guard let editor = current?.editor else { return false }
        editor.select(index)
        return true
    }
}

private extension UIColor {
    /// The outline, its points, and what's being added to it.
    static let keep = UIColor(red: 0, green: 0.7, blue: 0.2, alpha: 1)
    /// What's being cut out of it.
    static let cut = UIColor(red: 0.9, green: 0.15, blue: 0.15, alpha: 1)
}

private extension CALayer {
    func sharpen(for scale: Double) {
        contentsScale = scale
        for layer in sublayers ?? [] { layer.sharpen(for: scale) }
    }
}

private extension CGPath {
    static func line(through places: [SIMD2<Double>]) -> CGPath {
        let path = CGMutablePath()
        path.addLines(between: places.map(\.cgPoint))
        return path
    }

    static func dot(at place: SIMD2<Double>, size: Double) -> CGPath {
        CGPath(ellipseIn: CGRect(x: place.x - size / 2, y: place.y - size / 2, width: size, height: size), transform: nil)
    }

    static func square(at place: SIMD2<Double>, size: Double) -> CGPath {
        CGPath(rect: CGRect(x: place.x - size / 2, y: place.y - size / 2, width: size, height: size), transform: nil)
    }
}
