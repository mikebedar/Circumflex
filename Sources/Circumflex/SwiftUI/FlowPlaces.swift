import SwiftUI

/// Where everything in a ``TextFlow`` ended up: the places for text in the order it fills them, and what it runs around.
struct FlowPlaces {
    struct Frame {
        let id: PageItem.ID
        let part: TextFlowPart.Frame
        /// How tall it is, as SwiftUI sees it.
        var height: CGFloat { place.size.height }
        var width: CGFloat { place.size.width }
        /// How tall it would be if nobody told it how tall to be, or `nil` if it always has been told.
        let ownHeight: CGFloat?
        /// How many points of the flow there are to a point of its height.
        var scale: CGFloat { place.transform.d }
        fileprivate let place: Place

        /// The frame's columns in the order they're filled, as they are if it's `height` tall, in its own coordinates.
        fileprivate func columnRects(height: CGFloat) -> [CGRect] {
            let fromLeft = part.textFrame.columnRects(in: place.with(height: height).box.size)
            return part.direction == .rightToLeft ? fromLeft.reversed() : fromLeft
        }

        /// The frame's shape if it's `height` tall, in the coordinates that the columns are in on a page. `nil` if it's its box.
        fileprivate func outline(height: CGFloat) -> CGPath? {
            let place = place.with(height: height)
            var transform = place.transform
            return part.shape?.outline(in: place.size, part.direction).copy(using: &transform)
        }
    }

    let size: CGSize
    let frames: [Frame]
    let obstacles: [PageItem]

    /// What an obstacle shows, because the view itself does the showing. It's always the same one, so that two pages with the
    /// same things in the same places are equal.
    private static let nothing = UIImage()

    init(_ parts: [TextFlowPart], in geometry: GeometryProxy, contours: ContourCache) {
        var frames: [Frame] = [], obstacles: [PageItem] = []
        for part in parts {
            let points = geometry[part.anchors], place = Place(points)
            switch part.role {
            case .ownHeight, .text: break
            case .frame(let frame, let ownHeight):
                let own = Place(geometry[ownHeight]).size
                frames.append(Frame(id: "frame \(frames.count)", part: frame, ownHeight: own.width > 0 ? own.height : nil,
                                    place: place))
            case .obstacle(let outline, var runaround, let direction):
                var bounds = place.box
                if place.isFlipped { swap(&runaround.outset.left, &runaround.outset.right) }
                let drawn = if case .lines(let texts) = outline, !texts.isEmpty {
                    Self.outline(of: texts, in: points, geometry)
                } else {
                    outline.path(in: place.size, direction, isSlanted: place.isSlanted, contours)
                }
                if let path = drawn {
                    var transform = place.transform
                    guard let path = path.copy(using: &transform) else { continue }
                    bounds = path.boundingBoxOfPath
                    runaround.shape = .contour(.path(UnitPath(path, in: bounds)))
                }
                obstacles.append(.picture(id: "obstacle \(obstacles.count)", image: Self.nothing, frame: place.frame(of: bounds),
                                          rotation: .radians(place.rotation), runaround: runaround))
            }
        }
        size = geometry.size
        self.obstacles = obstacles
        self.frames = frames.enumerated().sorted { ($0.element.part.order, $0.offset) < ($1.element.part.order, $1.offset) }
            .map(\.element)
    }

    /// The outline of the lines of some texts, as they are in a view with these points. Text that's turned some other way than
    /// the view has an outline of its own.
    private static func outline(of texts: [TextBlock], in view: [CGPoint], _ geometry: GeometryProxy) -> CGPath {
        let path = CGMutablePath(), fromFlow = CGAffineTransform(toFlowOf: view).inverted()
        var upright: [CGRect] = []
        for text in texts {
            // If both places were rounded, the text could end up a hair further on in the view when all that's done is move it.
            let toView = CGAffineTransform(toFlowOf: geometry[text.anchors]).concatenating(fromFlow).rounded
            if toView.b == 0, toView.c == 0 {
                upright += text.lines.map { $0.applying(toView) }
            } else {
                path.addPath(.outline(ofLines: text.lines), transform: toView)
            }
        }
        path.addPath(.outline(ofLines: upright))
        return path
    }

    /// A page the size of the flow, with every column of its frames on it, and everything the text runs around in front of them.
    ///
    /// The columns are items of their own because an item's columns run the way its story is read, and these run the way
    /// everything else in the layout does.
    ///
    /// - Parameter heights: How tall each frame is to be. If there are fewer of these than frames, the chain ends there.
    func page(_ story: PageStory, heights: [CGFloat]) -> PageLayout {
        let columns = zip(frames, heights).flatMap { frame, height in
            let place = frame.place.with(height: height), outline = frame.outline(height: height)
            return frame.columnRects(height: height).enumerated().map { index, column in
                let column = column.offsetBy(dx: place.box.minX, dy: place.box.minY)
                let shape = outline.map { UnitPath($0, in: column) } ?? .rectangle
                return PageItem.text(id: "\(frame.id) column \(index)", frame: place.frame(of: column),
                                     rotation: .radians(place.rotation), shape: shape)
            }
        }
        var story = story
        story.frames = columns.map(\.id)
        return PageLayout(size: size, items: columns + obstacles, stories: [story])
    }

    /// Where the text went, as an app hears of it: frame by frame, with every frame's columns and lines in its own coordinates.
    ///
    /// - Parameter flow: The same, column by column, as ``page(_:heights:)`` has them.
    func story(_ flow: StoryFlow, heights: [CGFloat]) -> StoryFlow {
        var columns = flow.frames[...]
        let frames = zip(frames, heights).map { frame, height in
            let rects = frame.columnRects(height: height)
            defer { columns = columns.dropFirst(rects.count) }
            return FrameFlow(id: frame.id, columns: zip(rects, columns).map { rect, column in
                ColumnFlow(rect: rect, lines: column.lines.map { $0.moved(by: rect.origin) })
            })
        }
        return StoryFlow(id: flow.id, frames: frames, oversetRange: flow.oversetRange, text: flow.text)
    }

    /// Has every frame leave touches to what text runs around.
    func shareTouches() {
        let things = obstacles.filter { $0.runaround?.isInverted == false }.map { ($0.box, $0.placement.toPage) }
        for frame in frames {
            let toFrame = frame.place.toFlow.inverted()
            frame.part.memory.touches.leaveOut(things.map { Path($0).applying($1.concatenating(toFrame)) })
        }
    }
}

/// Where a view is in the flow. Things on a page can be turned but not slanted or turned over, so that's told apart: how the
/// view is turned, and what has become of its shape apart from that.
private struct Place {
    /// The view's own size, before anything was done to it.
    private(set) var size: CGSize
    let rotation: CGFloat
    /// From the view's own coordinates to ones that are turned as it is. Its top left corner is the origin of both.
    let transform: CGAffineTransform
    /// Whether what was the view's left is now its right.
    let isFlipped: Bool
    private let corner: CGPoint

    var isSlanted: Bool { transform.c != 0 }

    /// The view's box in the turned coordinates, or one as large as it if it's slanted.
    var box: CGRect {
        let middle = CGPoint(x: size.width / 2, y: size.height / 2).applying(transform)
        let width = size.width * abs(transform.a), height = size.height * transform.d
        return CGRect(x: middle.x - width / 2, y: middle.y - height / 2, width: width, height: height)
    }

    /// From the view's own coordinates to the flow's.
    var toFlow: CGAffineTransform {
        transform.concatenating(CGAffineTransform(rotationAngle: rotation))
            .concatenating(CGAffineTransform(translationX: corner.x, y: corner.y))
    }

    /// Everything is rounded, to a size you couldn't see. The same view can come out a hair larger or smaller as it
    /// moves, and an outline has to be worked out again for each new size.
    init(_ points: [CGPoint]) {
        func vector(to index: Int) -> CGVector {
            CGVector(dx: points[index].x - points[0].x, dy: points[index].y - points[0].y)
        }
        /// How often a step goes into the way from the first corner to another.
        func length(of side: CGVector, in step: CGVector) -> CGFloat {
            let step = hypot(step.dx, step.dy)
            return step > 0 ? rounded(hypot(side.dx, side.dy) / step, to: 256) : 0
        }
        var right = vector(to: 3)
        let down = vector(to: 4)
        size = CGSize(width: length(of: vector(to: 1), in: right), height: length(of: vector(to: 2), in: down))
        isFlipped = right.dx * down.dy < right.dy * down.dx
        if isFlipped { right = CGVector(dx: -right.dx, dy: -right.dy) }
        let angle = atan2(right.dy, right.dx), scale = rounded(hypot(right.dx, right.dy), to: 1_000_000)
        rotation = rounded(angle, to: 1_000_000)
        transform = CGAffineTransform(a: isFlipped ? -scale : scale, b: 0,
                                      c: rounded(down.dx * cos(angle) + down.dy * sin(angle), to: 1_000_000),
                                      d: rounded(down.dy * cos(angle) - down.dx * sin(angle), to: 1_000_000), tx: 0, ty: 0)
        corner = CGPoint(x: rounded(points[0].x, to: 256), y: rounded(points[0].y, to: 256))
    }

    /// The same view if it were another height, with its top where it is.
    func with(height: CGFloat) -> Place {
        var place = self
        place.size.height = height
        return place
    }

    /// The frame that puts an item where `rect` is, once it's turned.
    func frame(of rect: CGRect) -> CGRect {
        let middle = CGPoint(x: rect.midX, y: rect.midY).applying(CGAffineTransform(rotationAngle: rotation))
        return CGRect(x: corner.x + middle.x - rect.width / 2, y: corner.y + middle.y - rect.height / 2,
                      width: rect.width, height: rect.height)
    }
}

private func rounded(_ value: CGFloat, to parts: CGFloat) -> CGFloat { (value * parts).rounded() / parts }

private extension CGAffineTransform {
    /// From the coordinates of a view with these ``TextFlowPart/points`` to the flow's, as SwiftUI has them.
    init(toFlowOf points: [CGPoint]) {
        let corner = points[0], right = points[3], down = points[4]
        self.init(a: right.x - corner.x, b: right.y - corner.y, c: down.x - corner.x, d: down.y - corner.y,
                  tx: corner.x, ty: corner.y)
    }

    /// The same, as exact as a ``Place`` is.
    var rounded: CGAffineTransform {
        func part(_ value: CGFloat) -> CGFloat { Circumflex.rounded(value, to: 1_000_000) }
        return CGAffineTransform(a: part(a), b: part(b), c: part(c), d: part(d), tx: Circumflex.rounded(tx, to: 256),
                                 ty: Circumflex.rounded(ty, to: 256))
    }
}

private extension LineFlow {
    func moved(by offset: CGPoint) -> LineFlow {
        LineFlow(rect: rect.offsetBy(dx: offset.x, dy: offset.y), baseline: baseline + offset.y, range: range, text: text,
                 endsInHyphen: endsInHyphen, words: words?.offsetBy(dx: offset.x, dy: offset.y), fragment: fragment,
                 layout: layout)
    }
}
