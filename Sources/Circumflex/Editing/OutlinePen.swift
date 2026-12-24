import CoreGraphics
import simd

/// Decides what touches do to an outline.
///
/// It's told where a finger, an Apple Pencil or a pointer goes down, moves and lifts, as places on the screen and times in
/// seconds, and it says what that changed. It knows nothing about views, so all of it can be tested without any.
///
/// A touch on a point selects the point and drags it, and two quick taps switch it between corner and smooth. A touch on the
/// outline between points adds one, and drags that. A touch anywhere else draws a loop. The first one makes the outline. After
/// that, a loop that starts inside the outline is cut out of it, and one that starts outside is added to it, so any shape can
/// be made a piece at a time and nothing that's there is ever replaced by accident.
struct OutlinePen {
    typealias Index = EditableOutline.Index

    /// What's touching the screen, which says how exact it can be.
    enum Tip {
        case finger
        /// An Apple Pencil, or a pointer.
        case fine

        /// How near to a point is on it. That makes a target 44 points across for a finger.
        var reach: Double { self == .finger ? 22 : 12 }
        /// How near to the outline is on it. It's less than for a point, or there would be nowhere to start drawing in a
        /// narrow part.
        var sideReach: Double { reach / 2 }
        /// How far it moves before it's dragging and not tapping.
        var slack: Double { self == .finger ? 6 : 3 }
        /// How closely an outline follows the line that was drawn.
        var tolerance: Double { self == .finger ? 2.5 : 1.5 }
    }

    /// What a touch would take hold of.
    enum Grip: Equatable {
        case point(Index)
        case handle(EditableOutline.Handle, of: Index)
        case side(EditableOutline.Place)
        /// Nothing, so it draws, and this is what it would do to the outline.
        case paper(EditableOutline.Effect)
    }

    /// What has changed since the last time.
    enum Change: Equatable {
        case nothing
        /// Something that's only on the screen, like which point is selected.
        case display
        /// The outline, and whether that's the end of it or a finger is still moving.
        case outline(isFinished: Bool)
    }

    /// Something worth saying to whoever is drawing.
    enum Hint: Equatable {
        /// There's no outline yet, so draw one.
        case start
        /// The last line didn't come around to where it started, so it did nothing.
        case comeRound
        /// The last loop did nothing, because nothing would have been left.
        case nothingLeft
    }

    private(set) var outline: EditableOutline
    /// Where the picture's unit square is on the screen.
    private(set) var screen = CGAffineTransform.identity
    private(set) var selection: Index?
    /// The points there's room to show. Others can still be taken hold of, but only where there's none of these.
    private(set) var shown: [Index] = []
    /// The line being drawn, on the screen.
    private(set) var line: [SIMD2<Double>] = []
    private(set) var hint: Hint?

    /// The path as it was given, until something changes it.
    private var given: UnitPath?
    private var isPlaced = false
    private var touch: Touch?
    private var lastTap: (point: Index, time: Double)?

    private struct Touch {
        /// Where it went down. Once it's dragging, it's where it would have if it hadn't had to move that far to show it, so
        /// that nothing jumps.
        var start: SIMD2<Double>
        let tip: Tip
        let isSecondTap: Bool
        var grip: Grip
        /// The outline that moves are worked out from, each time from the beginning.
        var base: EditableOutline
        var isDragging = false
        /// What to go back to if it's cancelled.
        let before: (outline: EditableOutline, given: UnitPath?, selection: Index?)
    }

    init(path: UnitPath? = nil) {
        given = path?.elements.isEmpty == false ? path : nil
        outline = given.map(EditableOutline.init) ?? EditableOutline()
        hint = outline.isEmpty ? .start : nil
    }

    /// The outline as a path, or `nil` if there's nothing left of it. One that hasn't been changed is the one that was given.
    var path: UnitPath? { given ?? (outline.isEmpty ? nil : outline.path) }

    /// Says where the picture is on the screen.
    mutating func place(on screen: CGAffineTransform) {
        self.screen = screen
        if !isPlaced, screen.isInvertible {
            isPlaced = true
            outline.simplify(on: screen)
        }
        if touch == nil { chooseShown() }
    }

    private mutating func chooseShown() { shown = outline.landmarks(spacing: 26, including: selection, on: screen) }

    // MARK: Touches

    /// Whether a touch is moving something or drawing, and not only pressing or tapping.
    var isDragging: Bool { touch?.isDragging ?? false }

    /// What the line being drawn will do when it's finished, or `nil` if there isn't one.
    var effect: EditableOutline.Effect? {
        if isDragging, case .paper(let effect) = touch?.grip { effect } else { nil }
    }

    /// What a touch at a place would take hold of. It's `nil` well away from the picture and the outline, where a touch has
    /// nothing to do with them.
    func grip(at place: SIMD2<Double>, with tip: Tip) -> Grip? {
        var near = shown.map { (grip: Grip.point($0), place: outline[$0].position.applying(screen)) }
        if let selection {
            near += EditableOutline.Handle.allCases.compactMap { handle in
                handlePlace(handle, of: selection).map { (Grip.handle(handle, of: selection), $0) }
            }
        }
        if let nearest = near.min(by: { simd_distance($0.place, place) < simd_distance($1.place, place) }),
           simd_distance(nearest.place, place) <= tip.reach { return nearest.grip }
        if let side = outline.nearestPlace(to: place, within: tip.sideReach, on: screen) {
            // Where there's a point that isn't shown, taking hold of it is better than adding another one beside it.
            let hidden = outline.nearestPoint(to: place, within: tip.reach, among: outline.indices, on: screen)
            return hidden.map(Grip.point) ?? .side(side)
        }
        if outline.contains(place, on: screen) { return .paper(.cut) }
        let nearest = simd_clamp(place.applying(screen.inverted()), .zero, .one).applying(screen)
        return simd_distance(nearest, place) <= 44 ? .paper(.add) : nil
    }

    /// Where a point's handle is on the screen. If the side there has no handle, it's where one can be pulled out from, as long
    /// as that's far enough from the point to tell the two apart.
    func handlePlace(_ handle: EditableOutline.Handle, of index: Index) -> SIMD2<Double>? {
        let side = outline.side(from: index, by: handle).applying(screen)
        if side.control1 != side.start { return side.control1 }
        let reach = simd_distance(side.start, side.end) / 3
        return reach > Tip.finger.reach ? side.start + side.directions.fromStart * reach : nil
    }

    /// Whether the touch is wanted. One that has nothing to take hold of isn't, and nor is one that would draw when `mayDraw`
    /// says it can't.
    mutating func touchDown(at place: SIMD2<Double>, time: Double, with tip: Tip, mayDraw: Bool = true) -> Bool {
        guard touch == nil, screen.isInvertible, Self.isPossible(place) else { return false }
        // The second tap of two is for the point that had the first, even if one of its handles has come up under the finger.
        let tapped = lastTap.flatMap { tap in
            let distance = simd_distance(outline[tap.point].position.applying(screen), place)
            return time - tap.time < 0.35 && distance <= tip.reach ? tap.point : nil
        }
        guard let grip = tapped.map(Grip.point) ?? grip(at: place, with: tip) else { return false }
        if case .paper = grip {
            guard mayDraw else { return false }
            line = [place]
        }
        lastTap = nil
        touch = Touch(start: place, tip: tip, isSecondTap: tapped != nil, grip: grip, base: outline,
                      before: (outline, given, selection))
        if case .point(let index) = grip { selection = index }
        hint = nil
        chooseShown()
        return true
    }

    /// `places` are all those the touch has been through since the last time.
    mutating func touchMoved(through places: [SIMD2<Double>]) -> Change {
        let places = places.filter(Self.isPossible)
        guard var touch, let last = places.last else { return .nothing }
        defer { self.touch = touch }
        if case .paper = touch.grip { line += places }
        if !touch.isDragging {
            guard let clear = places.first(where: { simd_distance($0, touch.start) > touch.tip.slack }) else { return .nothing }
            touch.isDragging = true
            touch.start += (clear - touch.start).unit * touch.tip.slack
        }
        if case .side(let place) = touch.grip {
            let index = touch.base.addPoint(at: place)
            touch.grip = .point(index)
            (outline, selection) = (touch.base, index)
            chooseShown()
        }
        func moved(_ place: SIMD2<Double>) -> SIMD2<Double> { (place + last - touch.start).applying(screen.inverted()) }
        switch touch.grip {
        case .point(let index):
            outline = touch.base
            outline.movePoint(index, to: moved(touch.base[index].position.applying(screen)))
        case .handle(let handle, let index):
            outline = touch.base
            guard let place = handlePlace(handle, of: index) else { return .nothing }
            outline.moveHandle(handle, of: index, to: moved(place), on: screen)
        case .side, .paper:
            return .display
        }
        given = nil
        return .outline(isFinished: false)
    }

    mutating func touchUp(at time: Double) -> Change {
        guard let touch else { return .nothing }
        self.touch = nil
        defer {
            line = []
            chooseShown()
        }
        switch touch.grip {
        case .paper(let effect) where touch.isDragging:
            return finishLine(effect, touch.tip)
        case _ where touch.isDragging:
            return .outline(isFinished: true)
        case .point(let index):
            if touch.isSecondTap { return switchCorner(index) }
            lastTap = (index, time)
            return .display
        case .side(let place):
            selection = outline.addPoint(at: place)
            given = nil
            return .outline(isFinished: true)
        case .handle:
            return .nothing
        case .paper:
            guard selection != nil else { return .nothing }
            selection = nil
            return .display
        }
    }

    /// Puts everything back as it was before the touch.
    mutating func touchCancelled() -> Change {
        guard let touch else { return .nothing }
        let hasMoved = if case .paper = touch.grip { false } else { touch.isDragging }
        (outline, given, selection) = touch.before
        self.touch = nil
        line = []
        lastTap = nil
        chooseShown()
        return hasMoved ? .outline(isFinished: true) : .display
    }

    private mutating func finishLine(_ effect: EditableOutline.Effect, _ tip: Tip) -> Change {
        let picture = screen.inverted(), width = tip.tolerance * 2
        // What's added has to be on the picture. What's cut can go over the edge as far as it likes.
        let places = effect == .cut ? line : line.map { simd_clamp($0.applying(picture), .zero, .one).applying(screen) }
        hint = outline.isEmpty ? .start : nil
        guard var stroke = Stroke(places, tolerance: tip.tolerance) else { return .display }
        // Where there's nothing to spoil, any line that goes around something will do.
        if !outline.isEmpty { hint = .comeRound }
        guard outline.isEmpty || stroke.gap < 0.3 else { return .display }
        if !outline.isEmpty { stroke.settle(along: outline, effect, within: width, on: screen) }
        let shape = EditableOutline(loops: stroke.outline().map { $0.applying(picture) })
        guard !shape.isEmpty else { return .display }

        var changed = outline
        changed.apply(effect, shape, closing: width, on: screen)
        guard !changed.isEmpty else {
            hint = outline.isEmpty ? .start : .nothingLeft
            return .display
        }
        hint = nil
        guard changed != outline else { return .display }
        (outline, given, selection) = (changed, nil, nil)
        return .outline(isFinished: true)
    }

    /// Whether a touch could be there. No screen is a million points across, and a loop that size would take a very long time to
    /// work out.
    private static func isPossible(_ place: SIMD2<Double>) -> Bool { abs(place.x) < 1e6 && abs(place.y) < 1e6 }

    // MARK: Everything else

    mutating func select(_ index: Index?) {
        selection = index
        lastTap = nil
        chooseShown()
    }

    mutating func removePoint(_ index: Index) -> Change {
        change { $0.removePoint(index, on: $1) }
    }

    mutating func switchCorner(_ index: Index) -> Change {
        change(selecting: index) { $0.switchCorner(index, on: $1) }
    }

    /// Moves a point by so much on the screen, or all of the outline.
    mutating func move(_ index: Index?, by offset: SIMD2<Double>) -> Change {
        change(selecting: index) { outline, screen in
            let from = index.map { outline[$0].position } ?? .zero
            let place = (from.applying(screen) + offset).applying(screen.inverted())
            if let index { outline.movePoint(index, to: place) } else { outline.move(by: place - from) }
        }
    }

    /// Takes away all of the outline, so that another can be drawn.
    mutating func removeAll() -> Change {
        change { outline, _ in outline = EditableOutline() }
    }

    private mutating func change(selecting index: Index? = nil,
                                 _ body: (inout EditableOutline, CGAffineTransform) -> Void) -> Change {
        guard touch == nil, screen.isInvertible else { return .nothing }
        let before = outline
        body(&outline, screen)
        guard outline != before else { return .nothing }
        given = nil
        select(index)
        hint = outline.isEmpty ? .start : nil
        return .outline(isFinished: true)
    }
}
