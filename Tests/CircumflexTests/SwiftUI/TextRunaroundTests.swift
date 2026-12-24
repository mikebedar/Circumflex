import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// What text runs around is painted red, and then looked for in the picture SwiftUI makes of it. So it's SwiftUI that says where
/// everything is, and the text has to agree.
@Suite("Text running around a SwiftUI view") @MainActor
struct TextRunaroundTests {
    @Test("Text keeps to the outline you see, whatever its shape and whatever is done to the view",
          arguments: Thing.allCases, Change.allCases)
    func follows(_ thing: Thing, _ change: Change) throws {
        for direction in [LayoutDirection.leftToRight, .rightToLeft] {
            try expectTextToFollow("\(thing) \(change) \(direction)") {
                ZStack {
                    TextFlowFrame()
                    thing.view.changed(change)
                }
                .environment(\.layoutDirection, direction)
            }
        }
    }

    @Test("Text follows a view on every frame of an animation")
    func animation() async throws {
        let movement = Movement(), stage = Stage { MovingPage(movement: movement) }
        await stage.update()
        var places: Set<CGFloat> { Set(movement.frames.map(\.corners[0].x)) }
        await animate { movement.hasMoved.toggle() } until: { places.count > 6 }
        await stage.update()
        try #require(places.count > 3)
        for (number, frame) in movement.frames.enumerated() {
            let view = CGMutablePath()
            view.addLines(between: frame.corners)
            view.closeSubpath()
            func touches(_ line: LineFlow, from distance: CGFloat) -> Bool {
                view.intersects(CGPath(rect: line.rect.insetBy(dx: -distance, dy: -distance), transform: nil))
            }
            /// Where a corner of the view only just reaches into a line, the words on either side of it are kept a space apart.
            func isSpaced(_ line: LineFlow) -> Bool {
                let row = CGRect(x: 0, y: line.rect.minY, width: line.rect.maxX, height: line.rect.height)
                let corner = view.intersection(CGPath(rect: row, transform: nil)).boundingBoxOfPath
                return abs(line.rect.minX - corner.minX - Sample.georgia.pointSize / 4) < 0.5
            }
            for line in frame.flow.lines {
                #expect(!touches(line, from: -0.05), "Frame \(number): “\(line.text)” lies over the view")
                #expect(line.rect.minX == 0 || touches(line, from: 0.05) || isSpaced(line),
                        "Frame \(number): “\(line.text)” starts too far from the view")
            }
        }
    }

    @Test("Text keeps up with a shape that changes in an animation, and with how far it's to stay away", arguments: [false, true])
    func animatedShape(isOutset: Bool) async throws {
        let bar = Growth(), stage = Stage {
            TextFlow(Sample.text(Sample.paragraphs(6))) {
                ZStack(alignment: .topLeading) {
                    TextFlowFrame()
                    Color.clear.frame(width: 500, height: 200)
                        .textRunaround(Bar(width: isOutset ? 60 : bar.width), outset: Edges(isOutset ? bar.width - 60 : 0))
                    AnimatedNumber(number: bar.width) { bar.shown = $0 }
                }
            }
            .onFlowChange { bar.flow = $0 }
        }
        await stage.update()
        #expect(bar.flow?.lines.first.map { abs($0.rect.minX - 60) < 0.01 } == true)
        var between: [CGFloat] { bar.frames.map(\.shown).filter { $0 > 60 && $0 < 400 } }
        await animate { bar.width = bar.width == 60 ? 400 : 60 } until: { between.count > 6 }
        await stage.update()
        try #require(!between.isEmpty)
        for frame in bar.frames {
            let beside = frame.flow.lines.filter { $0.rect.maxY < 200 }
            #expect(beside.allSatisfy { abs($0.rect.minX - frame.shown) < 1 },
                    "The shape ends at \(frame.shown), and the text beside it starts at \(beside.map(\.rect.minX))")
        }
    }

    @Test("Text goes into the holes of a shape only if it's told it can", arguments: [true, false])
    func holes(ignored: Bool) throws {
        let flow = try flow(around: Ring(), size: 300, ignoresHoles: ignored)
        let hole = CGRect(x: 200, y: 100, width: 200, height: 200)
        let inside = flow.lines.filter { hole.contains(CGPoint(x: $0.rect.midX, y: $0.rect.midY)) }
        #expect(inside.isEmpty == ignored)
    }

    @Test("Text stays inside a shape that's turned inside out")
    func insideOut() throws {
        let flow = try flow(around: Circle(), size: 300, isInverted: true)
        let circle = CGPath(ellipseIn: CGRect(x: 150, y: 50, width: 300, height: 300), transform: nil)
        try #require(flow.lines.count > 8)
        #expect(flow.lines.allSatisfy { line in line.rect.corners.allSatisfy { circle.contains($0) } })
    }

    @Test("A shape's distances go with it when the view is turned over", arguments: [false, true])
    func unevenDistances(isFlipped: Bool) throws {
        let flow = try Stage.flow {
            Color.red.frame(width: 100, height: 100).textRunaround(outset: Edges(top: 0, left: 60, bottom: 0, right: 5))
                .scaleEffect(x: isFlipped ? -1 : 1)
        }
        let beside = flow.lines.filter { $0.rect.minY > 150 && $0.rect.maxY < 250 }
        let left = try #require(beside.map(\.rect.maxX).filter { $0 < 300 }.max())
        let right = try #require(beside.map(\.rect.minX).filter { $0 > 300 }.min())
        #expect(isFlipped ? left > 230 && right == 410 : left < 190 && right == 355)
    }

    @Test("A text frame can be inside a view that text runs around")
    func nested() throws {
        let flow = try Stage.flow {
            VStack { TextFlowFrame().frame(width: 80, height: 40) }.textRunaround(outset: 0)
        }
        #expect(flow.frames.count == 2)
    }

    @Test("A shape that isn't there is no obstacle, and one that makes no sense does no harm", arguments: Nonsense.allCases)
    func nonsense(_ shape: Nonsense) throws {
        let plain = try Stage.flow { EmptyView() }, flow = try flow(around: shape, size: 100)
        if shape == .empty || shape == .line { #expect(flow.lines.map(\.text) == plain.lines.map(\.text)) }
    }

    /// An app can show what it hears about the text. If no page were equal to the one before, that would go on for ever.
    @Test("Things that aren't anywhere, or that aren't numbers, don't have the text reported again and again")
    func settles() async {
        let odd = CGFloat.nan, circle = Color.clear.textRunaround(Circle()), quote = Text("Words").textRunaround(.lines)
        var things: [(name: String, view: AnyView)] = Nonsense.allCases.map { ("\($0)", AnyView(Color.clear.textRunaround($0))) }
        things += [
            ("no size", AnyView(circle.scaleEffect(0))), ("offset", AnyView(circle.offset(x: odd, y: .infinity))),
            ("scale", AnyView(circle.scaleEffect(odd))), ("angle", AnyView(circle.rotationEffect(.radians(odd)))),
            ("distance", AnyView(Color.clear.textRunaround(outset: Edges(odd)))),
            ("line width", AnyView(Color.clear.textRunaround(minimumLineWidth: odd))),
            ("frame's offset", AnyView(TextFlowFrame().offset(x: odd))),
            ("frame's angle", AnyView(TextFlowFrame().rotationEffect(.radians(odd)))),
            ("gutter", AnyView(TextFlowFrame(columns: 2, gutter: odd))),
            ("line spacing", AnyView(EmptyView())),
            ("quote's offset", AnyView(quote.offset(x: odd))), ("quote's scale", AnyView(quote.scaleEffect(0))),
            ("words' offset", AnyView(Text("Words").offset(x: odd).textRunaround(.lines))),
            ("words' angle", AnyView(Text("Words").rotationEffect(.radians(odd)).textRunaround(.lines))),
            ("quote's distance", AnyView(Text("Words").textRunaround(.lines, outset: Edges(odd)))),
        ]
        for thing in things {
            let listener = Listener()
            let stage = Stage {
                TextFlow(Sample.text("Some words")) { TextFlowFrame().overlay { thing.view } }
                    .onFlowChange { _ in listener.reports = min(listener.reports + 1, 50) }
                    .overlay { Text("\(listener.reports)") }
                    .lineSpacing(thing.name == "line spacing" ? odd : 0)
            }
            await stage.update()
            #expect(listener.reports == 1, "\(thing.name)")
        }
    }

    /// An outline is worked out again for every new size, so a size that wavered in the last digit would slow a drag down.
    @Test("A view that's only moved keeps its size and shape to the last digit",
          arguments: [Thing.circle, .centered, .texts, .flow], Change.allCases)
    func steady(_ thing: Thing, _ change: Change) async {
        let movement = Movement()
        var items: [PageItem] = []
        let stage = Stage {
            thing.view.changed(change).offset(x: movement.x)
                .overlayPreferenceValue(TextFlowPart.Key.self) { parts in
                    GeometryReader { geometry in
                        let _ = items += FlowPlaces(parts, in: geometry, contours: ContourCache()).obstacles
                        Color.clear
                    }
                }
        }
        for step in 1...20 {
            movement.x = CGFloat(step) * 13.37
            await stage.update()
        }
        #expect(Set(items.map(\.frame.midX)).count > 10)
        #expect(Set(items.map(\.frame.width)).count == 1 && Set(items.map(\.frame.height)).count == 1)
        #expect(Set(items.map(\.runaround)).count == 1)
    }

    /// SwiftUI shows everything on whole pixels, so a view's size can be a pixel more in one place than in another.
    @Test("When all of a flow moves, however little, its text goes with it and stays the same", arguments: [Thing.circle, .centered, .flow])
    func together(_ thing: Thing) async {
        let movement = Movement()
        var reports = 0
        let stage = Stage {
            TextFlow(Sample.text(Sample.paragraphs(6)), wrapping: .optimal) {
                ZStack {
                    TextFlowFrame(columns: 2)
                    thing.view.frame(width: 150.3, height: 110.4)
                }
            }
            .onFlowChange { _ in reports += 1 }
            .frame(width: 333.3, height: 222.2)
            .offset(x: movement.x, y: movement.x / 2)
        }
        for step in 1...30 {
            movement.x = CGFloat(step) * 0.13
            await stage.update()
        }
        #expect(reports == 1)
    }

    private func flow(around shape: some Shape, size: CGFloat, isInverted: Bool = false,
                      ignoresHoles: Bool = true) throws -> StoryFlow {
        try Stage.flow {
            Color.red.frame(width: size, height: size)
                .textRunaround(shape, outset: 4, isInverted: isInverted, ignoresHoles: ignoresHoles)
        }
    }

    /// Lines are broken as soon as they're full, so how near they come to the outline says whether they follow it.
    private func expectTextToFollow(_ name: String, @ViewBuilder _ content: @escaping () -> some View) throws {
        var flow: StoryFlow?
        let text = Sample.text(Sample.paragraphs(12).replacingOccurrences(of: "\n", with: " "))
        let stage = Stage { TextFlow(text, wrapping: .character, content: content).onFlowChange { flow = $0 }.background(.white) }
        let picture = stage.photograph()
        Render.save(picture.image, as: "swiftui \(name)")
        try #require(flow?.oversetRange != nil, "\(name): there isn't enough text to fill the frame")
        picture.expectRedToBeFollowed(by: try #require(flow).lines, name)
    }
}

private extension CGRect {
    var corners: [CGPoint] {
        [CGPoint(x: minX, y: minY), CGPoint(x: maxX, y: minY), CGPoint(x: maxX, y: maxY), CGPoint(x: minX, y: maxY)]
    }
}

enum Nonsense: String, CaseIterable, Shape {
    case empty, line, notANumber, infinite, enormous

    nonisolated func path(in rect: CGRect) -> Path {
        switch self {
        case .empty: Path()
        case .line: Path { $0.addLines([.zero, CGPoint(x: 100, y: 0)]) }
        case .notANumber: Path { $0.addLines([.zero, CGPoint(x: CGFloat.nan, y: 40), CGPoint(x: 100, y: 100)]) }
        case .infinite: Path(CGRect.infinite)
        case .enormous: Path(ellipseIn: CGRect(x: -1e12, y: -1e12, width: 2e12, height: 2e12))
        }
    }
}

@Observable @MainActor private final class Listener {
    var reports = 0
}

@Observable @MainActor private final class Movement {
    var hasMoved = false
    var x: CGFloat = 0
    /// Where the text went and where the view's corners were, for every frame that has been drawn.
    @ObservationIgnored private(set) var frames: [(flow: StoryFlow, corners: [CGPoint])] = []
    @ObservationIgnored var corners: [CGPoint] = [] { didSet { note() } }
    @ObservationIgnored var flow: StoryFlow? { didSet { note() } }

    /// Both are told in the same update, but there's no saying which comes first.
    private func note() {
        DispatchQueue.main.async { if let flow = self.flow { self.frames.append((flow, self.corners)) } }
    }
}

/// As wide as an app says, which can change in an animation.
private struct Bar: Shape {
    var width: CGFloat
    var animatableData: CGFloat { get { width } set { width = newValue } }

    func path(in rect: CGRect) -> Path { Path(CGRect(x: 0, y: 0, width: width, height: rect.height)) }
}

/// Tells what a number is on every frame of an animation.
private struct AnimatedNumber: View, Animatable {
    var number: CGFloat
    let action: (CGFloat) -> Void
    nonisolated var animatableData: CGFloat { get { number } set { number = newValue } }

    var body: some View { Color.clear.onChange(of: number, initial: true) { action(number) } }
}

@Observable @MainActor private final class Growth {
    var width: CGFloat = 60
    /// Where the text went and how wide the shape was, for every frame that has been drawn.
    @ObservationIgnored private(set) var frames: [(flow: StoryFlow, shown: CGFloat)] = []
    @ObservationIgnored var shown: CGFloat = 0 { didSet { note() } }
    @ObservationIgnored var flow: StoryFlow? { didSet { note() } }

    /// Both are told in the same update, but there's no saying which comes first.
    private func note() {
        DispatchQueue.main.async { if let flow = self.flow { self.frames.append((flow, self.shown)) } }
    }
}

/// A view that's moved, turned, scaled and made wider all at once.
private struct MovingPage: View {
    let movement: Movement

    var body: some View {
        let hasMoved = movement.hasMoved
        TextFlow(Sample.text(Sample.paragraphs(12))) {
            ZStack {
                TextFlowFrame()
                Color.red.frame(width: hasMoved ? 180 : 90, height: 60)
                    .textRunaround(outset: 0)
                    .anchorPreference(key: Corners.self, value: Corners.all) { $0 }
                    .rotationEffect(.degrees(hasMoved ? 140 : 0))
                    .scaleEffect(hasMoved ? 1.4 : 0.7)
                    .offset(x: hasMoved ? 120 : -160, y: hasMoved ? 40 : -70)
            }
        }
        .onFlowChange { movement.flow = $0 }
        .onCorners { movement.corners = $0 }
    }
}
