import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// The text here is nothing but black blocks, so every line is a bar, and the text is wherever it's black. What's outside the
/// shape is painted red in a picture with no text in it. So it's SwiftUI that says where the shape is, and the text has to agree.
@Suite("Text that fills a SwiftUI shape") @MainActor
struct ShapedFrameTests {
    enum Form: String, CaseIterable, Shape {
        case circle, ellipse, rounded, capsule, arrow, ring, pieces, star

        nonisolated func path(in rect: CGRect) -> Path {
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
            }
            switch self {
            case .circle: return Circle().path(in: rect)
            case .ellipse: return Ellipse().path(in: rect)
            case .rounded: return RoundedRectangle(cornerRadius: 50).path(in: rect)
            // SwiftUI doesn't draw a capsule that's turned quite along the path that it says it has.
            case .capsule: return Path(Capsule().path(in: rect).cgPath)
            // Not the same on both sides, nor the other way up.
            case .arrow:
                let corners = [(0, 0.5), (0.5, 0), (0.5, 0.25), (1, 0.25), (1, 0.6), (0.5, 0.6), (0.5, 1)] as [(CGFloat, CGFloat)]
                return Path { $0.addLines(corners.map(point)); $0.closeSubpath() }
            case .ring:
                let hole = Path(ellipseIn: rect.insetBy(dx: rect.width / 3, dy: rect.height / 3))
                return Ellipse().path(in: rect).subtracting(hole)
            case .pieces:
                return Path { path in
                    let width = rect.width * 0.45
                    path.addEllipse(in: CGRect(origin: rect.origin, size: CGSize(width: width, height: rect.height)))
                    path.addRect(CGRect(origin: point(0.55, 0.3), size: CGSize(width: width, height: rect.height / 2)))
                }
            // It crosses itself, so its middle is inside twice over.
            case .star:
                return Path { path in
                    path.addLines((0..<5).map { corner in
                        let angle = CGFloat(corner) * 0.8 * .pi - .pi / 2
                        return point(0.5 + cos(angle) / 2, 0.5 + sin(angle) / 2)
                    })
                    path.closeSubpath()
                }
            }
        }
    }

    private static let blocks = NSAttributedString(string: String(repeating: "\u{2588}", count: 4000),
                                                   attributes: [.font: UIFont(name: "Menlo", size: 7)!])

    private func photograph(_ text: NSAttributedString, _ form: Form, _ change: Change, columns: Int,
                            _ direction: LayoutDirection) -> Photograph {
        Stage {
            TextFlow(text, wrapping: .character) {
                TextFlowFrame(columns: columns, gutter: 20, shape: form)
                    .background {
                        if text.length == 0 { Color.red.padding(-30).overlay { form.fill(.white) } }
                    }
                    .frame(width: 280, height: 200)
                    .changed(change)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(\.layoutDirection, direction)
            }
            .background(.white)
        }
        .photograph()
    }

    @Test("It fills the shape you see, whatever that is and whatever is done to the frame",
          arguments: Form.allCases, Change.allCases)
    func fills(_ form: Form, _ change: Change) {
        let all = [(LayoutDirection.leftToRight, 1), (.rightToLeft, 1), (.leftToRight, 3)]
        // This way each of them has a turn with every shape, and with everything that's done to a frame.
        let turn = Form.allCases.firstIndex(of: form)! + Change.allCases.firstIndex(of: change)!
        for (direction, columns) in isLong ? all : [all[turn % all.count]] {
            let shape = photograph(NSAttributedString(), form, change, columns: columns, direction)
            let text = photograph(Self.blocks, form, change, columns: columns, direction)
            let name = "\(form) \(change) \(columns) \(direction)"
            Render.save(text.image, as: "shape \(name)")
            var inside = 0, filled = 0, outside = 0
            for y in 2..<398 {
                for x in 2..<598 {
                    let isBlack = text.color(x: x, y: y)[0] < 100
                    // A pixel at the edge can be either.
                    let isRed = [(0, 0), (-2, 0), (2, 0), (0, -2), (0, 2)].allSatisfy { shape.isRed(x: x + $0, y: y + $1) }
                    if isRed, isBlack { outside += 1 }
                    // There's red all around the shape.
                    if let first = shape.red[y].first, let last = shape.red[y].last, !shape.isRed(x: x, y: y),
                       (first.lowerBound...last.upperBound).contains(x) { inside += 1; filled += isBlack ? 1 : 0 }
                }
            }
            #expect(outside == 0, "\(name): \(outside) pixels of text are outside the shape")
            // The rest is between the columns, or in corners that are too narrow for anything.
            let least = Double(inside) * (columns == 1 ? 0.6 : 0.45)
            #expect(inside > 9000 && Double(filled) > least, "\(name): only \(filled) of \(inside) pixels have text")
        }
    }

    @Test("Its lines are the same as in a frame on a page", arguments: [1, 3])
    func likeOnAPage(columns: Int) throws {
        let text = Sample.text(Sample.paragraphs(8)), box = CGRect(x: 0, y: 0, width: 600, height: 400)
        var flow: StoryFlow?
        _ = Stage { TextFlow(text) { TextFlowFrame(columns: columns, shape: Ellipse()) }.onFlowChange { flow = $0 } }
        let page = PageLayout(size: box.size, items: [.text(id: "frame", frame: box, columns: columns, shape: .ellipse)],
                              stories: [PageStory(text: text, frames: ["frame"])])
        let lines = try #require(flow).lines, expected = PageComposer().compose(page).stories[0].lines
        #expect(lines.count > 20 && lines.map(\.text) == expected.map(\.text))
        for (line, other) in zip(lines, expected) {
            let distance = hypot(line.rect.minX - other.rect.minX, line.rect.minY - other.rect.minY)
            #expect(distance < 0.1, "“\(line.text)” is at \(line.rect.origin), and on a page at \(other.rect.origin)")
        }
    }

    @Test("Where people read from right to left, text starts in the column on the right, and the shape is the other way around")
    func rightToLeft() throws {
        var flow: StoryFlow?
        _ = Stage {
            TextFlow(Sample.text(Sample.paragraphs(1))) { TextFlowFrame(columns: 2, gutter: 20, shape: Form.arrow) }
                .onFlowChange { flow = $0 }
                .environment(\.layoutDirection, .rightToLeft)
        }
        // The arrow points to the right here, so it's at its tallest where the column on the right begins.
        let columns = try #require(flow?.frames.first).columns, first = try #require(columns.first?.lines.first).rect
        #expect(columns.map(\.rect.minX) == [310, 0])
        #expect(first.minY < 80 && first.minX - 310 < 60)
    }

    /// Something in a scroll view that's 300 points wide.
    private func size(of text: NSAttributedString, in frame: some View) async -> (size: CGSize, flow: StoryFlow?) {
        var size = CGSize.zero, flow: StoryFlow?, reports = 0
        let stage = Stage {
            ScrollView {
                TextFlow(text) { frame.onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 } }
                    .onFlowChange { (flow, reports) = ($0, reports + 1) }
                    .frame(width: 300)
            }
        }
        await stage.update()
        let last = reports
        for _ in 1...3 { await stage.update() }
        #expect(reports == last, "It's still changing.")
        return (size, flow)
    }

    @Test("In a scroll view a circle that's to stay one is as tall as it's wide, whether that's enough for the text or not",
          arguments: [1, 9])
    func circle(paragraphs: Int) async {
        let text = Sample.text(Sample.paragraphs(paragraphs))
        let (size, flow) = await size(of: text, in: TextFlowFrame(shape: Circle()).aspectRatio(1, contentMode: .fit))
        #expect(size == CGSize(width: 300, height: 300) && flow?.isOverset == (paragraphs > 1))
    }

    /// The taller the frame, the more there is above the circle and below it, but the circle itself doesn't grow.
    @Test("A shape that never has room for the text, however tall the frame, is given up on", arguments: [1, 9])
    func neverEnough(paragraphs: Int) async throws {
        let text = Sample.text(Sample.paragraphs(paragraphs))
        let (size, flow) = await size(of: text, in: TextFlowFrame(shape: Circle()))
        let plain = await self.size(of: text, in: TextFlowFrame()).size
        #expect(flow?.isOverset == (paragraphs > 1))
        if paragraphs > 1 { #expect(size == plain) } else { #expect(size.height > plain.height && size.height <= 300) }
    }

    @Test("The text keeps up with a shape that changes in an animation")
    func animated() async throws {
        let bar = Growth(), stage = Stage {
            TextFlow(Sample.text(Sample.paragraphs(6)), wrapping: .character) {
                ZStack {
                    TextFlowFrame(shape: Bar(width: bar.width))
                    AnimatedNumber(number: bar.width) { bar.shown = $0 }
                }
            }
            .onFlowChange { bar.flow = $0 }
        }
        await stage.update()
        var between: [CGFloat] { bar.frames.map(\.shown).filter { $0 > 60 && $0 < 400 } }
        await animate { bar.width = bar.width == 60 ? 400 : 60 } until: { between.count > 6 }
        await stage.update()
        try #require(!between.isEmpty)
        for frame in bar.frames {
            let end = frame.flow.lines.map(\.rect.maxX).max() ?? 0
            #expect(end < frame.shown + 0.1 && end > frame.shown - 14, "It ends at \(frame.shown), and the text at \(end)")
        }
    }

    @Test("A shape with nothing in it is the whole frame, and one that makes no sense does no harm", arguments: Nonsense.allCases)
    func nonsense(_ shape: Nonsense) throws {
        var flows: [StoryFlow] = []
        for isPlain in [true, false] {
            _ = Stage {
                TextFlow(Sample.text(Sample.paragraphs(5))) {
                    if isPlain { TextFlowFrame(columns: 2) } else { TextFlowFrame(columns: 2, shape: shape) }
                }
                .onFlowChange { flows.append($0) }
            }
        }
        #expect(flows.count == 2)
        if shape != .notANumber { #expect(flows[0].difference(from: flows[1]) == nil) }
    }
}

private extension Photograph {
    func isRed(x: Int, y: Int) -> Bool { red[y].contains { $0.contains(x) } }
}
