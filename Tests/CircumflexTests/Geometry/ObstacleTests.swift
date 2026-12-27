import Testing
import UIKit
@testable import Circumflex

@Suite("What an item closes to text")
struct ObstacleTests {
    private static let frame = PageItem.text(id: "text", frame: CGRect(x: 0, y: 0, width: 300, height: 300))
    private static let column = CGRect(x: 0, y: 0, width: 300, height: 300)
    private static let box = CGRect(x: 100, y: 100, width: 100, height: 100)

    /// A picture twice as wide as it's high.
    private static let image = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 1)).image {
        $0.fill(CGRect(x: 0, y: 0, width: 2, height: 1))
    }

    private func obstacle(_ runaround: Runaround, clip: ClippingPath? = nil, scaling: PageItem.Picture.Scaling = .stretch,
                          in box: CGRect = box, turned: CGFloat = 0, over frame: PageItem = frame) -> Obstacle? {
        let picture = PageItem.Picture(Self.image, scaling: scaling, clippingPath: clip)
        let item = PageItem(id: "item", frame: box, rotation: .radians(turned), runaround: runaround, content: .picture(picture))
        return Obstacle(item, over: frame, contours: ContourCache())
    }

    // MARK: Against brute force

    // The last one has edges that nearly lie along each other, with a crack between them that's too fine to see.
    @Test("Any outline, however it's turned and set, closes what brute force says it should",
          arguments: Array(0..<100) + [332_249])
    func anything(seed: Int) {
        let scene = Scene(seed: seed)
        #expect(scene.problems() == [], "\(scene)")
    }

    @Test("Letters, spirals, combs and scattered pieces close what brute force says they should, straight and turned",
          arguments: ["A", "B", "&", "8", "spiral", "comb", "scatter"], [0, 0.4])
    func difficultShapes(name: String, turn: CGFloat) {
        var dice = Dice(1)
        let scatter = CGMutablePath()
        for _ in 0..<40 {
            let place = dice.point(0...0.9)
            scatter.addEllipse(in: CGRect(x: place.x, y: place.y, width: dice.number(0.02...0.1), height: 0.05))
        }
        let path = switch name {
        case "spiral": Shapes.spiral()
        case "comb": Shapes.comb()
        case "scatter": UnitPath(scatter, in: Shapes.unit)
        default: Shapes.letter(Character(name))
        }
        for outset in [Edges(6), Edges(top: 2, left: 14, bottom: 9, right: 0)] {
            for ignoresHoles in [true, false] {
                let runaround = Runaround(.contour(.path(path)), outset: outset, ignoresHoles: ignoresHoles)
                let item = PageItem.picture(id: "item", image: Self.image, frame: CGRect(x: 40, y: 50, width: 210, height: 180),
                                            rotation: .radians(turn), runaround: runaround)
                let scene = Scene(item, over: Self.frame)
                #expect(scene.problems() == [], "\(scene)")
            }
        }
    }

    // MARK: What text runs around

    @Test("A box grows and shrinks as a box, with square corners", arguments: [
        Edges(10), Edges(-10), Edges(-49), Edges(top: 1, left: 2, bottom: 3, right: 4),
        Edges(top: 10, left: -5, bottom: 0, right: 7),
    ])
    func box(outset: Edges) throws {
        let grown = CGRect(x: 100 - outset.left, y: 100 - outset.top,
                           width: 100 + outset.left + outset.right, height: 100 + outset.top + outset.bottom)
        // An outline in the shape of the box does the same if it's not the same distance all around, and if it gets smaller.
        let outline = Runaround.Shape.contour(.path(UnitPath(CGPath(rect: Shapes.unit, transform: nil), in: Shapes.unit)))
        for shape in outset.isUniform && outset.top > 0 ? [.box] : [.box, outline] {
            let obstacle = try #require(obstacle(Runaround(shape, outset: outset)))
            #expect(abs(obstacle.left - grown.minX) < 0.01 && abs(obstacle.right - grown.maxX) < 0.01)
            #expect(abs(obstacle.top - grown.minY) < 0.01 && abs(obstacle.bottom - grown.maxY) < 0.01)
            for y in [grown.minY + 0.02, grown.midY, grown.maxY - 0.03] {
                let spans = obstacle.blocked(from: y, to: y + 0.01, in: Self.column)
                #expect(spans.count == 1 && abs(spans[0].start - grown.minX) < 0.01 && abs(spans[0].end - grown.maxX) < 0.01)
            }
        }
        #expect(obstacle(Runaround(.box, outset: -50)) == nil, "There's nothing left of it")
    }

    @Test("Without an outline to follow, text runs around the box")
    func noOutline() {
        let box = obstacle(Runaround(.box, outset: 8))
        #expect(box != nil)
        #expect(obstacle(Runaround(.clippingPath, outset: 8)) == box)
        #expect(obstacle(Runaround(.box, outset: 8), clip: .ellipse) == box)
        // There's nothing to trace in text, and it has no clipping path.
        for shape in [Runaround.Shape.clippingPath, .contour(.alphaChannel()), .contour(.nonWhiteAreas())] {
            let item = PageItem.text(id: "item", frame: Self.box, runaround: Runaround(shape, outset: 8))
            #expect(Obstacle(item, over: Self.frame, contours: ContourCache()) == box)
        }
    }

    @Test("What a picture's box cuts off doesn't push text, but an outline drawn for the text counts in full")
    func outsideTheBox() throws {
        // The picture fills its box, so half of it hangs out on either side: from 50 to 250.
        let shown = try #require(obstacle(Runaround(.clippingPath, outset: 0), clip: .ellipse, scaling: .fill))
        #expect(abs(shown.left - 100) < 0.001 && abs(shown.right - 200) < 0.001)
        let traced = try #require(obstacle(Runaround(.contour(.alphaChannel()), outset: 0), scaling: .fill))
        #expect(abs(traced.left - 100) < 0.001 && abs(traced.right - 200) < 0.001)
        let drawn = try #require(obstacle(Runaround(.contour(.ellipse), outset: 0), scaling: .fill))
        #expect(abs(drawn.left - 50) < 0.02 && abs(drawn.right - 250) < 0.02)
        // It fits its box, so there's nothing in the top and bottom quarters.
        let fitted = try #require(obstacle(Runaround(.contour(.alphaChannel()), outset: 0), scaling: .fit))
        #expect(abs(fitted.top - 125) < 0.001 && abs(fitted.bottom - 175) < 0.001)
    }

    @Test("An outline with nothing inside it closes nothing", arguments: [false, true], Runaround.Behavior.allCases)
    func nothingInside(isInverted: Bool, behavior: Runaround.Behavior) {
        let there = CGPoint(x: 0.2, y: 0.3), back = CGPoint(x: 0.8, y: 0.6)
        let all: [[UnitPath.Element]] = [[], [.move(there)], [.move(there), .line(back)],
                                         [.move(there), .line(back), .line(there), .close]]
        for elements in all {
            for shape in [Runaround.Shape.clippingPath, .contour(.path(UnitPath(elements: elements)))] {
                let runaround = Runaround(shape, outset: 12, behavior: behavior, isInverted: isInverted)
                #expect(obstacle(runaround, clip: .path(UnitPath(elements: elements))) == nil)
            }
        }
        let clear = UIGraphicsImageRenderer(size: CGSize(width: 9, height: 9)).image { _ in }
        let item = PageItem.picture(id: "item", image: clear, frame: Self.box, clippingPath: .alphaChannel(),
                                    runaround: Runaround(.clippingPath, outset: 12, behavior: behavior, isInverted: isInverted))
        #expect(Obstacle(item, over: Self.frame, contours: ContourCache()) == nil)
        // Something with no width or no height has nothing inside it either.
        for size in [CGSize(width: 0, height: 100), CGSize(width: 100, height: 0), .zero] {
            for shape in [Runaround.Shape.box, .clippingPath, .contour(.ellipse), .contour(.alphaChannel())] {
                let runaround = Runaround(shape, outset: 12, behavior: behavior, isInverted: isInverted)
                #expect(obstacle(runaround, in: CGRect(origin: Self.box.origin, size: size)) == nil, "\(size), \(shape)")
            }
        }
    }

    @Test("An item that isn't over a frame leaves its text alone, even if the text would have to stay inside it",
          arguments: [Runaround.Shape.box, .contour(.ellipse)], [false, true])
    func elsewhere(shape: Runaround.Shape, isInverted: Bool) {
        let runaround = Runaround(shape, outset: 12, isInverted: isInverted)
        #expect(obstacle(runaround, in: Self.box.offsetBy(dx: 220, dy: 0)) == nil)
        #expect(obstacle(runaround, in: Self.box.offsetBy(dx: 180, dy: 0)) != nil)
    }

    @Test("An item reaches as far across the page as what it closes, or as its shape if text has to stay inside it")
    func reach() throws {
        func reach(_ runaround: Runaround?, turned: CGFloat = 0) -> CGRect? {
            let picture = PageItem.Picture(Self.image, scaling: .stretch)
            let item = PageItem(id: "item", frame: Self.box, rotation: .radians(turned), runaround: runaround,
                                content: .picture(picture))
            return Obstacle.reach(of: item, contours: ContourCache())
        }
        let uneven = Edges(top: 1, left: 2, bottom: 3, right: 4)
        // It's twice as wide and high as the item, and in the same place.
        let ellipse = CGPath(ellipseIn: CGRect(x: -0.5, y: -0.5, width: 2, height: 2), transform: nil)
        let large = Runaround.Shape.contour(.path(UnitPath(ellipse, in: Shapes.unit)))
        let expected: [(CGRect?, CGRect)] = [
            (reach(Runaround(.box, outset: uneven)), CGRect(x: 98, y: 99, width: 106, height: 104)),
            (reach(Runaround(.box, outset: uneven), turned: .pi / 2), CGRect(x: 97, y: 98, width: 104, height: 106)),
            (reach(Runaround(large, outset: 5)), CGRect(x: 45, y: 45, width: 210, height: 210)),
            (reach(Runaround(.box, outset: 5, isInverted: true)), Self.box),
            (reach(Runaround(large, outset: 5, isInverted: true)), CGRect(x: 50, y: 50, width: 200, height: 200)),
        ]
        for (found, right) in expected {
            let found = try #require(found)
            #expect(abs(found.minX - right.minX) < 0.02 && abs(found.maxX - right.maxX) < 0.02, "\(found), \(right)")
            #expect(abs(found.minY - right.minY) < 0.02 && abs(found.maxY - right.maxY) < 0.02, "\(found), \(right)")
        }
        #expect(reach(nil) == nil)
        #expect(reach(Runaround(.contour(.path(UnitPath())), outset: 5)) == nil, "There's nothing in it")
    }

    @Test("Nothing that's only just out of an item's reach is closed by it", arguments: 0..<60)
    func outOfReach(seed: Int) throws {
        var scene = Scene(seed: seed), dice = Dice(seed), runaround = try #require(scene.item.runaround)
        let contours = ContourCache(), margin = dice.pick([0, dice.number(0...200)]), way = dice.number(-3.2...3.2)
        let wide = scene.frame.box.insetBy(dx: -margin, dy: 0), page = wide.applying(scene.frame.placement.toPage)
        func isInReach() -> Bool { Obstacle.reach(of: scene.item, contours: contours)?.intersects(page) == true }
        // A few hundred steps are enough to get away from the frame.
        for _ in 0..<1000 where isInReach() {
            scene.item.frame.origin.x += 2 * cos(way)
            scene.item.frame.origin.y += 2 * sin(way)
        }
        #expect(!isInReach(), "\(scene)")
        #expect(Obstacle(scene.item, over: scene.frame, contours: contours, margin: margin) == nil, "\(scene)")
        // An inverted one doesn't count in a frame that its shape isn't over.
        if runaround.isInverted { runaround = Runaround(runaround.shape, outset: 0, ignoresHoles: runaround.ignoresHoles) }
        scene.item.runaround = runaround
        let truth = BruteForce(scene.item, over: scene.frame)
        #expect(!truth.isSurelyClosed(truth.region(at: wide.minX, from: 0, to: wide.maxY, in: wide, .right)), "\(scene)")
    }

    @Test("Something beside a frame counts if it's near enough, but it closes nothing in the columns",
          arguments: Runaround.Behavior.allCases, Runaround.Side.allCases)
    func beside(behavior: Runaround.Behavior, side: Runaround.Side) throws {
        // It's 20 points to the right of the frame.
        let item = PageItem.picture(id: "item", image: Self.image, frame: Self.box.offsetBy(dx: 220, dy: 0),
                                    runaround: Runaround(.box, outset: 0, side: side, behavior: behavior))
        #expect(Obstacle(item, over: Self.frame, contours: ContourCache(), margin: 19) == nil)
        let near = try #require(Obstacle(item, over: Self.frame, contours: ContourCache(), margin: 21))
        #expect(near.blocked(from: 120, to: 132, in: Self.column) == [])
        #expect(near.covered(from: 120, to: 132, in: Self.column.insetBy(dx: -300, dy: 0)) == [Span(320, 420)])
    }

    @Test("Cutting one end off something fine leaves the point at the other end where it is")
    func needle() throws {
        let needle = ClippingPath.path(Shapes.polygon([
            CGPoint(x: -0.5, y: 0.49), CGPoint(x: 0.9, y: 0.5), CGPoint(x: -0.5, y: 0.51),
        ]))
        let whole = try #require(obstacle(Runaround(.contour(needle), outset: 0)))
        #expect(abs(whole.left - 50) < 0.001 && abs(whole.right - 190) < 0.05)
        let cut = try #require(obstacle(Runaround(.clippingPath, outset: 0), clip: needle))
        #expect(abs(cut.left - 100) < 0.001 && abs(cut.right - whole.right) < 0.001)
    }

    @Test("Where an outline runs back along itself, none of what's inside is lost", arguments: [
        [(3, 1), (2, 2), (2, 1), (1, 1)], [(6, 2), (6, 4), (4, 2), (8, 2)], [(4, 0), (1, 2), (2, 0), (1, 0)],
    ])
    func backAlongItself(corners: [(Int, Int)]) {
        let size = CGFloat(corners.map { max($0.0, $0.1) }.max() ?? 1)
        let outline = Shapes.polygon(corners.map { CGPoint(x: CGFloat($0.0) / size, y: CGFloat($0.1) / size) })
        let item = PageItem.picture(id: "item", image: Self.image, frame: Self.box,
                                    runaround: Runaround(.contour(.path(outline)), outset: 0))
        #expect(Scene(item, over: Self.frame).problems() == [])
    }

    @Test("Pieces that share an edge have no crack between them for text to keep away from", arguments: 0..<12)
    func sharedEdges(seed: Int) {
        var dice = Dice(seed)
        let tiles = CGMutablePath(), across = dice.whole(2...7), side = 1 / CGFloat(across)
        for tile in 0..<across * across where dice.isLucky(0.8) {
            tiles.addRect(CGRect(x: CGFloat(tile % across) * side, y: CGFloat(tile / across) * side, width: side, height: side))
        }
        let path = ClippingPath.path(UnitPath(tiles, in: Shapes.unit)), box = CGRect(x: 40, y: 50, width: 210, height: 180)
        let item = PageItem.picture(id: "item", image: Self.image, frame: box, rotation: .radians(dice.pick([0, 0.4])),
                                    runaround: Runaround(.contour(path), outset: 5, isInverted: true, ignoresHoles: false))
        #expect(Scene(item, over: Self.frame).problems() == [], "Seed \(seed)")
    }

    @Test("What's added around a shape comes off its holes, until there's nothing left of them", arguments: [0, 8, 19, 21, 60])
    func holes(outset: CGFloat) throws {
        // The hole is 40 points across, in the middle of the box.
        let ring = Runaround(.contour(.path(Shapes.ring(hole: 0.4))), outset: Edges(outset), ignoresHoles: false)
        let gaps = try #require(obstacle(ring)).blocked(from: 149.9, to: 150.1, in: Self.column).gaps(in: Span(101, 199))
        #expect(gaps.count == (outset < 20 ? 1 : 0) && abs(gaps.reduce(0) { $0 + $1.width } - max(0, 40 - 2 * outset)) < 0.1)
    }

    @Test("A scribble that crosses itself more often than anyone could follow is solid, and another one isn't")
    func scribble() throws {
        var dice = Dice(1)
        for (lines, isSolid) in [(800, false), (1200, true)] {
            let scribble = Shapes.polygon((0..<lines).map { _ in dice.point() })
            let obstacle = try #require(obstacle(Runaround(.contour(.path(scribble)), outset: 0)))
            let spans = obstacle.blocked(from: obstacle.top + 1, to: obstacle.top + 2, in: Self.column)
            let isClosedAllAlong = spans.count == 1 && spans[0].width > obstacle.right - obstacle.left - 0.01
            #expect(isClosedAllAlong == isSolid, "\(lines) lines")
        }
    }

    @Test("The line that can be drawn around what's closed is where text stops", arguments: 0..<60)
    func edge(seed: Int) throws {
        var scene = Scene(seed: seed), dice = Dice(seed), runaround = try #require(scene.item.runaround)
        (runaround.behavior, runaround.side) = (.beside, .both)
        scene.item.runaround = runaround
        let contours = ContourCache(), page = CGRect(origin: .zero, size: scene.frame.frame.size)
        guard let obstacle = Obstacle(scene.item, over: scene.frame, contours: contours) else { return }
        var toFrame = scene.item.placement.toPage.concatenating(scene.frame.placement.toPage.inverted())
        let path = try #require(contours.runaroundPath(of: scene.item)?.copy(using: &toFrame))
        // Nearer to it than a twentieth of a point is too close to call.
        let line = path.copy(strokingWithWidth: 0.1, lineCap: .round, lineJoin: .round, miterLimit: 1)
        for _ in 0..<100 {
            let point = CGPoint(x: dice.number(0...page.width), y: dice.number(0...page.height))
            guard !line.contains(point) else { continue }
            let isClosed = obstacle.blocked(from: point.y, to: point.y + 0.001, in: page)
                .contains { $0.start < point.x && point.x < $0.end }
            #expect(isClosed == (path.contains(point) != runaround.isInverted), "\(point), \(scene)")
        }
    }

    // MARK: Columns

    @Test("If text goes where there's most room, that's the roomier side, and the same one all the way down", arguments: 0..<30)
    func roomierSide(seed: Int) throws {
        var scene = Scene(seed: seed)
        scene.item.runaround?.behavior = .beside
        scene.item.runaround?.isInverted = false
        func obstacle(_ side: Runaround.Side) -> Obstacle? {
            scene.item.runaround?.side = side
            return Obstacle(scene.item, over: scene.frame, contours: ContourCache())
        }
        guard let both = obstacle(.both), let left = obstacle(.left), let right = obstacle(.right),
              let largest = obstacle(.largest) else { return }
        for column in try #require(scene.frame.textFrame).columnRects(in: scene.frame.frame.size) {
            let lines = Array(stride(from: max(column.minY, both.top), to: min(column.maxY, both.bottom), by: 1))
            func blocked(_ obstacle: Obstacle) -> [[Span]] { lines.map { obstacle.blocked(from: $0, to: $0 + 1, in: column) } }
            let beside = blocked(both).filter { !$0.isEmpty }
            let onLeft = beside.reduce(0) { $0 + $1[0].start - column.minX }
            let onRight = beside.reduce(0) { $0 + column.maxX - $1[$1.count - 1].end }
            // If they're much the same, either will do.
            guard abs(onLeft - onRight) > 0.1 * (onLeft + onRight) else { continue }
            #expect(blocked(largest) == blocked(onLeft > onRight ? left : right), "\(scene)")
        }
    }

    @Test("A picture that borders on a column leaves it alone, whatever rounding does",
          arguments: Runaround.Behavior.allCases, Runaround.Side.allCases)
    func borders(behavior: Runaround.Behavior, side: Runaround.Side) {
        var dice = Dice(1)
        let drawn = UnitPath(CGPath(rect: Shapes.unit, transform: nil), in: Shapes.unit)
        for page in 0..<200 {
            let size = CGSize(width: dice.number(200...600), height: dice.number(200...600))
            let turn = dice.pick([0, .pi / 2, .pi, dice.number(-3...3)])
            let frame = PageItem.text(id: "text", frame: CGRect(origin: dice.point(-40...40), size: size),
                                      rotation: .radians(turn), columns: 3, insets: Edges(dice.number(0...20)))
            let columns = frame.textFrame!.columnRects(in: size), y = columns[0].minY
            // The box, the edge of the picture and the outline that was drawn around it are all the same.
            let shape = [Runaround.Shape.box, .contour(.alphaChannel()), .contour(.path(drawn))][page % 3]
            // One is as wide as the gap between the outer columns. The other lies along the tops of all three.
            let between = CGRect(x: columns[0].maxX, y: y + 50, width: columns[2].minX - columns[0].maxX, height: 80)
            let above = CGRect(x: 0, y: y - 60, width: size.width, height: 60)
            for (place, bordering) in [(between, [columns[0], columns[2]]), (above, columns)] {
                let middle = CGPoint(x: place.midX, y: place.midY).applying(frame.placement.toPage)
                let box = CGRect(origin: middle, size: place.size).offsetBy(dx: -place.width / 2, dy: -place.height / 2)
                guard let obstacle = obstacle(Runaround(shape, outset: 0, side: side, behavior: behavior), in: box, turned: turn,
                                              over: frame)
                else { continue }
                for column in bordering { #expect(obstacle.blocked(from: y + 60, to: y + 72, in: column) == [], "Page \(page)") }
            }
        }
    }

    @Test("Text only jumps in the columns that something is in")
    func jumping() throws {
        let frame = PageItem.text(id: "text", frame: CGRect(x: 0, y: 0, width: 300, height: 300), columns: 2,
                                  insets: Edges(top: 60, left: 0, bottom: 0, right: 0))
        let columns = try #require(frame.textFrame).columnRects(in: frame.frame.size)
        let whole = columns.map { [Span($0.minX, $0.maxX)] }
        func blocked(_ behavior: Runaround.Behavior, _ box: CGRect, from y: CGFloat) -> [[Span]] {
            let obstacle = obstacle(Runaround(.contour(.ellipse), outset: 5, behavior: behavior), in: box, over: frame)
            return columns.map { obstacle?.blocked(from: y, to: y + 12, in: $0) ?? [] }
        }
        // Over the space above the columns, as a heading would be.
        #expect(blocked(.jumpToNextColumn, CGRect(x: 0, y: 0, width: 300, height: 50), from: 200) == [[], []])
        // Over the second column only, from 95 to 205.
        let over = CGRect(x: 200, y: 100, width: 50, height: 100)
        #expect(blocked(.jumpOver, over, from: 80) == [[], []])
        #expect(blocked(.jumpOver, over, from: 90) == [[], whole[1]])
        #expect(blocked(.jumpOver, over, from: 206) == [[], []])
        #expect(blocked(.jumpToNextColumn, over, from: 80) == [[], []])
        #expect(blocked(.jumpToNextColumn, over, from: 90) == [[], whole[1]])
        #expect(blocked(.jumpToNextColumn, over, from: 280) == [[], whole[1]])
    }

    @Test("The next opening is the next place with more room")
    func nextOpening() throws {
        func next(_ runaround: Runaround, turned: CGFloat = 0, below y: CGFloat) -> CGFloat? {
            obstacle(runaround, turned: turned)?.nextOpening(below: y, height: 12, in: Self.column)
        }
        let ellipse = Runaround.Shape.contour(.ellipse)
        for turn in [0, .pi / 2, .pi] as [CGFloat] {
            let foot = try #require(next(Runaround(.box, outset: 5), turned: turn, below: 120))
            #expect(abs(foot - 205) < 0.001, "The foot of the box")
        }
        #expect(next(Runaround(.box, outset: 5), below: 60) == .infinity, "It isn't in the way there")
        #expect(try abs(#require(next(Runaround(ellipse, outset: 5, behavior: .jumpOver), below: 120)) - 205) < 0.001)
        #expect(next(Runaround(ellipse, outset: 5, behavior: .jumpToNextColumn), below: 120) == .infinity)
        #expect(try abs(#require(next(Runaround(ellipse, outset: 5), below: 100)) - 150) < 0.1, "The widest place")
        #expect(next(Runaround(ellipse, outset: 5), below: 170) == 171, "There's more with every step")
        // It can stop on the way, but not go past.
        let inside = try #require(next(Runaround(ellipse, outset: 5, isInverted: true), below: 0))
        #expect((100...105.1).contains(inside), "The top of the inside")
        #expect(next(Runaround(ellipse, outset: 5, isInverted: true), below: 200) == .infinity)
    }

    // MARK: Everything else

    @Test("Obstacles that say they're the same close the same", arguments: 0..<40)
    func equality(seed: Int) throws {
        let scene = Scene(seed: seed), contours = ContourCache()
        func obstacle(_ change: (inout PageItem) -> Void) -> Obstacle? {
            var item = scene.item
            change(&item)
            return Obstacle(item, over: scene.frame, contours: contours)
        }
        guard let first = obstacle({ _ in }) else { return }
        #expect(obstacle { _ in } == first)
        let others = [
            obstacle { $0.frame.origin.x += 7 }, obstacle { $0.radians += 0.1 }, obstacle { $0.frame.size.width *= 1.1 },
            obstacle { $0.runaround?.outset = 3 }, obstacle { $0.runaround?.side = .right },
            obstacle { $0.runaround?.behavior = .jumpOver },
            obstacle { $0.runaround?.isInverted.toggle() }, obstacle { $0.runaround?.ignoresHoles.toggle() },
            obstacle { $0.runaround?.shape = .box }, obstacle { $0.runaround?.minimumTextWidth += 1 },
        ]
        let columns = try #require(scene.frame.textFrame).columnRects(in: scene.frame.frame.size)
        func answers(_ obstacle: Obstacle) -> [[Span]] {
            columns.flatMap { column in
                stride(from: column.minY, to: column.maxY, by: 9).map { obstacle.blocked(from: $0, to: $0 + 9, in: column) }
            }
        }
        for other in others.compactMap({ $0 }) {
            #expect(other != first || (answers(other) == answers(first) && other.minimumTextWidth == first.minimumTextWidth))
        }
    }

    @Test("No size, angle, distance or outline is too strange", .timeLimit(.minutes(5)))
    func strangeInput() {
        let bad = [CGFloat.nan, .infinity, -.infinity, .greatestFiniteMagnitude, -1e12, 0, .leastNonzeroMagnitude, -30]
        let boxes = [Self.box, .null, .infinite, .zero] + bad.flatMap {
            [CGRect(x: $0, y: 50, width: 90, height: 90), CGRect(x: 50, y: 50, width: 90, height: $0)]
        }
        let points = bad.map { CGPoint(x: $0, y: 0.5) } + [CGPoint(x: 0.2, y: 0.9)]
        let zigzag = (0..<1000).map { CGPoint(x: CGFloat($0 * 7919 % 1009) / 1009, y: CGFloat($0) / 1000) }
        let curve = UnitPath.Element.curve(points[8], control1: .zero, control2: points[3])
        let paths = [.ellipse, Shapes.polygon(points), Shapes.polygon(zigzag), UnitPath(elements: points.map { .line($0) }),
                     UnitPath(elements: [.close, .close]), UnitPath(elements: [curve, .close, .line(points[8]), .line(.zero)])]
        var runarounds = paths.map { Runaround(.contour(.path($0)), outset: 5, side: .largest) }
        runarounds += paths.map { Runaround(.contour(.path($0)), outset: 5, isInverted: true, ignoresHoles: false) }
        runarounds += [Runaround(.box, outset: 5, behavior: .jumpOver), Runaround(.box, outset: 5, isInverted: true)]
        runarounds += [Runaround(.box, outset: 5, behavior: .makeRoom)]
        runarounds += [Runaround(.contour(.ellipse), outset: 5, behavior: .makeRoom)]
        runarounds += bad.map { Runaround(.contour(.ellipse), outset: Edges($0)) }
        runarounds += bad.map { Runaround(.box, outset: Edges(top: $0, left: 1, bottom: 1, right: 1)) }
        let contours = ContourCache()
        for (number, runaround) in runarounds.enumerated() {
            for (index, box) in boxes.enumerated() where number < 2 || index < 2 || (number + index) % 5 == 0 {
                for turn in [0, bad[(number + index) % bad.count]] {
                    let item = PageItem.picture(id: "item", image: Self.image, frame: box, rotation: .radians(turn),
                                                runaround: runaround)
                    let reach = Obstacle.reach(of: item, contours: contours)
                    _ = contours.runaroundPath(of: item)
                    for frame in [Self.frame, PageItem.text(id: "text", frame: box)] {
                        guard let obstacle = Obstacle(item, over: frame, contours: contours) else { continue }
                        #expect(reach?.intersects(frame.box.applying(frame.placement.toPage)) == true)
                        for y in [CGFloat(0), 120, .nan, .infinity] {
                            let spans = obstacle.blocked(from: y, to: y + 12, in: Self.column)
                            #expect(spans == spans.joined(in: Span(0, 300)))
                            let next = obstacle.nextOpening(below: y, height: 12, in: Self.column)
                            #expect(next > y || next == .infinity || y.isNaN)
                        }
                        for column in [Self.column, CGRect(x: 0, y: 0, width: 300, height: 1e300)] {
                            let foot = obstacle.foot(in: column)
                            #expect(foot.map { $0 > column.minY && $0 <= column.maxY } ?? true, "\(foot ?? 0) for \(box)")
                        }
                    }
                }
            }
        }
    }
}
