import Testing
import UIKit
@testable import Circumflex

@Suite("Text runs around pictures")
struct RunaroundTests {
    /// A page of text in columns with one item over it.
    private static func page(_ item: PageItem, columns: Int = 1, turned: CGFloat = 0, insets: Edges = 0) -> PageLayout {
        let size = CGSize(width: 480, height: 480), frame = CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 20)
        let text = Sample.text(Sample.paragraphs(9), font: UIFont(name: "Georgia", size: 10.5)!) { $0.alignment = .justified }
        let story = PageStory(id: "story", text: text, frames: ["text"], wrapping: .init(hyphenates: true))
        let words = PageItem.text(id: "text", frame: frame, rotation: .radians(turned), columns: columns, insets: insets)
        return PageLayout(size: size, items: [words, item], stories: [story])
    }

    private static func columns(of page: PageLayout) throws -> [ColumnFlow] {
        try #require(PageComposer().compose(page)[frame: "text"]).columns
    }

    /// A picture of something on nothing, or if nothing's drawn, of a tint that's pale enough to see text through.
    private static func image(_ draw: ((CGContext) -> Void)? = nil) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 800, height: 800), format: format).image { renderer in
            UIColor.systemTeal.withAlphaComponent(draw == nil ? 0.3 : 1).setFill()
            UIColor.systemTeal.setStroke()
            if let draw { draw(renderer.cgContext) } else { renderer.fill(CGRect(x: 0, y: 0, width: 800, height: 800)) }
        }
    }

    /// The body of a jug, and its handle.
    private static let jug = image { context in
        UIBezierPath(roundedRect: CGRect(x: 40, y: 80, width: 440, height: 660), cornerRadius: 90).fill()
        context.setLineWidth(56)
        context.strokeEllipse(in: CGRect(x: 380, y: 190, width: 380, height: 380))
    }

    /// Something with a long neck, and nothing straight about it.
    private static let swan = Shapes.soft([
        (0.30, 0.02), (0.44, 0.10), (0.40, 0.30), (0.36, 0.44), (0.60, 0.42), (0.98, 0.36), (0.94, 0.72), (0.70, 0.96),
        (0.30, 0.94), (0.06, 0.76), (0.10, 0.52), (0.26, 0.30), (0.24, 0.16), (0.02, 0.18), (0.10, 0.06),
    ].map { CGPoint(x: $0.0, y: $0.1) })

    // MARK: Checked against Core Graphics

    /// Where text can't go in a frame, drawn by Core Graphics in the frame's coordinates, four pixels to a point.
    private struct Closed {
        private let size: (width: Int, height: Int)
        private var pixels: [UInt8]

        /// Everything inside a path or nearer to it than `outset`. If it's inverted, everything outside it is what's closed.
        init(_ path: CGPath, outset: CGFloat, isInverted: Bool = false, in frame: CGSize) {
            size = (Int(frame.width) * 4, Int(frame.height) * 4)
            pixels = [UInt8](repeating: isInverted ? 255 : 0, count: size.width * size.height)
            pixels.withUnsafeMutableBytes { [size] bytes in
                let context = CGContext(data: bytes.baseAddress, width: size.width, height: size.height, bitsPerComponent: 8,
                                        bytesPerRow: size.width, space: CGColorSpaceCreateDeviceGray(),
                                        bitmapInfo: CGImageAlphaInfo.none.rawValue)!
                context.translateBy(x: 0, y: CGFloat(size.height))
                context.scaleBy(x: 4, y: -4)
                context.setFillColor(gray: isInverted ? 0 : 1, alpha: 1)
                context.addPath(path)
                context.fillPath()
                guard outset > 0 else { return }
                context.setStrokeColor(gray: 1, alpha: 1)
                context.setLineWidth(2 * outset)
                context.setLineJoin(.round)
                context.addPath(path)
                context.strokePath()
            }
        }

        /// The parts of a column that are free all the way from one height to another.
        func free(from minY: CGFloat, to maxY: CGFloat, in column: CGRect) -> [Span] {
            let rows = max(0, Int(minY * 4))..<min(size.height, Int((maxY * 4).rounded(.up)))
            let places = Int(column.minX * 4)..<min(size.width, Int(column.maxX * 4))
            var spans: [Span] = []
            for x in places where rows.allSatisfy({ pixels[$0 * size.width + x] < 128 }) {
                let place = Span(CGFloat(x) / 4, CGFloat(x + 1) / 4)
                if spans.last?.end == place.start { spans[spans.count - 1].end = place.end } else { spans.append(place) }
            }
            return spans
        }
    }

    /// A shape for text to run around, and how it's turned and set.
    struct Example: CustomTestStringConvertible {
        let testDescription: String
        var path: UnitPath
        /// Whether the picture is cut to the path, or has the shape drawn in it and has to be traced.
        var isTraced = false
        var outset: CGFloat = 8
        var turned: CGFloat = 0
        var frameTurned: CGFloat = 0
        var columns = 1
        var ignoresHoles = false
        var isInverted = false

        static let all = [
            Example(testDescription: "an ellipse", path: .ellipse),
            Example(testDescription: "a star over two columns", path: Shapes.star(), outset: 5, columns: 2),
            Example(testDescription: "a large letter, turned", path: Shapes.letter("S"), outset: 6, turned: 0.4),
            Example(testDescription: "two circles", path: Shapes.islands),
            Example(testDescription: "a ring with text inside it", path: Shapes.ring(hole: 0.8), outset: 4),
            Example(testDescription: "text inside an ellipse", path: .ellipse, outset: 7, isInverted: true),
            Example(testDescription: "a turned text frame", path: Shapes.star(points: 3, waist: 0.7), turned: -0.2,
                    frameTurned: 0.3, columns: 2),
            Example(testDescription: "no space around it", path: swan, outset: 0),
            Example(testDescription: "a silhouette that's traced", path: swan, isTraced: true, ignoresHoles: true),
        ]

        var item: PageItem {
            let picture = isTraced ? PageItem.Picture(RunaroundTests.image { context in
                context.addPath(path.cgPath(in: CGRect(x: 0, y: 0, width: 800, height: 800)))
                context.fillPath()
            }) : PageItem.Picture(RunaroundTests.image(), clippingPath: .path(path))
            return PageItem(id: "picture", frame: CGRect(x: 110, y: 100, width: 260, height: 260), rotation: .radians(turned),
                            runaround: Runaround(isTraced ? .contour(.alphaChannel()) : .clippingPath, outset: Edges(outset),
                                                 isInverted: isInverted, ignoresHoles: ignoresHoles), content: .picture(picture))
        }
    }

    @Test("Text keeps its distance all around, and wastes none of the room there is", arguments: Example.all)
    func keepsItsDistance(example: Example) throws {
        let item = example.item, page = Self.page(item, columns: example.columns, turned: example.frameTurned)
        let frame = page.items[0]
        var toFrame = item.placement.toPage.concatenating(frame.placement.toPage.inverted())
        let path = try #require(example.path.cgPath(in: CGRect(origin: .zero, size: item.frame.size)).copy(using: &toFrame))
        // A traced outline can be out by a pixel or so of the picture, and Core Graphics by part of one of its own.
        let slack: CGFloat = example.isTraced ? 1 : 0.4
        func closed(_ outset: CGFloat) -> Closed {
            Closed(path, outset: outset, isInverted: example.isInverted, in: frame.frame.size)
        }
        let near = closed(example.outset - slack), exact = closed(example.outset)
        var places = 0
        for column in try Self.columns(of: page) {
            var foot = column.rect.minY
            for parts in Dictionary(grouping: column.lines, by: \.rect.minY).sorted(by: { $0.key < $1.key }).map(\.value) {
                let line = parts[0].rect, free = near.free(from: line.minY, to: line.maxY, in: column.rect)
                for part in parts {
                    let isClear = free.contains { $0.start < part.rect.minX + 0.3 && $0.end > part.rect.maxX - 0.3 }
                    #expect(isClear, "\(part.text) is too close")
                }
                // If a line isn't straight below the last, nothing much would have fitted in between.
                for y in stride(from: foot, to: line.minY - 0.5, by: 0.5) {
                    let room = exact.free(from: y, to: y + line.height, in: column.rect).filter { $0.width > 80 }
                    #expect(room.isEmpty, "There was room at \(y), above \(parts[0].text)")
                }
                // Text starts wherever there's room for it and goes right up to the end, unless that's the end of a paragraph.
                for room in exact.free(from: line.minY, to: line.maxY, in: column.rect) where room.width > 80 {
                    let part = parts.first { abs($0.rect.minX - room.start) < slack + 0.6 }
                    if parts.last?.text.last?.isNewline == true, room.start > parts[parts.count - 1].rect.minX - 1 { continue }
                    #expect(part != nil, "Nothing starts at \(room.start) beside \(parts[0].text)")
                    guard let part, part.text.last?.isNewline != true else { continue }
                    #expect(abs(part.rect.maxX - room.end) < slack + 0.6, "\(part.text) doesn't reach \(room.end)")
                    places += 1
                }
                foot = line.maxY
            }
        }
        #expect(places > 12, "There's enough to go by")
    }

    // MARK: Where text goes

    private static let middle = CGRect(x: 140, y: 140, width: 200, height: 200)

    /// The parts of every line that's level with an item in the middle of the page, line by line from the top, as spans of the
    /// frame.
    private func beside(_ path: UnitPath, _ change: (inout Runaround) -> Void = { _ in }) throws -> [[Span]] {
        var runaround = Runaround(.clippingPath, outset: 6)
        change(&runaround)
        let picture = PageItem.Picture(Self.image(), clippingPath: .path(path))
        let item = PageItem(id: "picture", frame: Self.middle, runaround: runaround, content: .picture(picture))
        let lines = try #require(Self.columns(of: Self.page(item)).first).lines
            .filter { $0.rect.maxY > 114.1 && $0.rect.minY < 325.9 }
        let rows = Dictionary(grouping: lines, by: \.rect.minY).sorted { $0.key < $1.key }.map(\.value)
        // Reading goes from left to right, and then down.
        #expect(lines.map(\.range.location) == rows.flatMap { $0.sorted { $0.rect.minX < $1.rect.minX } }.map(\.range.location))
        return rows.map { $0.map { Span($0.rect.minX, $0.rect.maxX) } }
    }

    @Test("A line goes on beyond a picture, between two of them, and into a hole if it may")
    func bothSides() throws {
        #expect(try beside(.ellipse).filter { $0.count == 2 }.count > 12)
        // The circles are 70 points wide, with 60 between them, from 190 to 250.
        func between(_ left: CGFloat, _ right: CGFloat, _ rows: [[Span]]) -> Int {
            rows.filter { $0.count == 3 && $0[1].start > left && $0[1].end < right }.count
        }
        #expect(try between(190, 250, beside(Shapes.islands)) > 4)
        #expect(try between(190, 250, beside(Shapes.islands) { $0.minimumTextWidth = 60 }) == 0, "It's too narrow")
        let ring = Shapes.ring(hole: 0.8)
        #expect(try between(140, 300, beside(ring) { $0.ignoresHoles = false }) > 6)
        #expect(try beside(ring).allSatisfy { $0.count < 3 })
    }

    @Test("Text keeps to the side it's told to")
    func oneSide() throws {
        #expect(try beside(.ellipse) { $0.side = .left }.allSatisfy { $0.count == 1 && $0[0].start < 1 })
        let right = try beside(.ellipse) { $0.side = .right }
        #expect(right.dropFirst().dropLast().allSatisfy { $0.count == 1 && $0[0].start > 200 })
        // There's more on the left of this one.
        let leaning = Shapes.polygon([CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0.6, y: 1)])
        #expect(try beside(leaning) { $0.side = .largest } == beside(leaning) { $0.side = .left })
    }

    @Test("Text jumps over a picture, or to the next column")
    func jumps() throws {
        #expect(try beside(.ellipse) { $0.behavior = .jumpOver }.isEmpty)
        func item(_ box: CGRect) -> PageItem {
            .picture(id: "picture", image: Self.image(), frame: box, clippingPath: .ellipse,
                     runaround: Runaround(.clippingPath, outset: 6, behavior: .jumpToNextColumn))
        }
        // In the frame, it's in the way from 114 to 226, and in the first of its two columns only.
        let columns = try Self.columns(of: Self.page(item(CGRect(x: 60, y: 140, width: 100, height: 100)), columns: 2))
        #expect(columns[0].lines.count > 5 && columns[0].lines.allSatisfy { $0.rect.maxY < 114.1 })
        #expect(columns[1].lines.count > 20 && columns[1].lines[0].rect.minY < 1)
        #expect(columns[1].lines[0].range.location == columns[0].lines.last.map { NSMaxRange($0.range) })
        // Over the space at the top of the frame, it isn't in any column's way.
        let below = Self.page(item(CGRect(x: 20, y: 20, width: 440, height: 80)), columns: 2,
                              insets: Edges(top: 100, left: 0, bottom: 0, right: 0))
        #expect(try Self.columns(of: below).allSatisfy { $0.lines.first?.rect.minY == 100 && $0.lines.count > 20 })
    }

    // MARK: Proofs

    /// The page as it would be printed, with the edge of the area that text keeps out of drawn in.
    private static func proof(of page: PageLayout) -> CGImage {
        let composer = PageComposer(), format = UIGraphicsImageRendererFormat()
        format.scale = 2
        return UIGraphicsImageRenderer(size: page.size, format: format).image { renderer in
            UIColor.white.setFill()
            renderer.fill(CGRect(origin: .zero, size: page.size))
            composer.draw(page, in: renderer.cgContext)
            for item in page.items {
                guard let path = composer.contours.runaroundPath(of: item) else { continue }
                renderer.cgContext.saveGState()
                renderer.cgContext.concatenate(item.placement.toPage)
                renderer.cgContext.addPath(path)
                renderer.cgContext.setStrokeColor(UIColor.systemPink.cgColor)
                renderer.cgContext.setLineWidth(0.5)
                renderer.cgContext.strokePath()
                renderer.cgContext.restoreGState()
            }
        }.cgImage!
    }

    @Test("Proofs")
    func proofs() {
        func save(_ item: PageItem, columns: Int = 1, turned: CGFloat = 0, as name: String) {
            Render.save(Self.proof(of: Self.page(item, columns: columns, turned: turned)), as: name)
        }
        for (number, example) in Example.all.enumerated() {
            save(example.item, columns: example.columns, turned: example.frameTurned, as: "runaround-\(number + 1)")
        }
        for ignoresHoles in [true, false] {
            let runaround = Runaround(.contour(.alphaChannel()), outset: 6, ignoresHoles: ignoresHoles)
            save(.picture(id: "jug", image: Self.jug, frame: CGRect(x: 60, y: 60, width: 360, height: 360), runaround: runaround),
                 as: ignoresHoles ? "jug" : "jug-hole")
        }
        let letter = Shapes.letter("&", font: UIFont(name: "Georgia-Bold", size: 400)!)
        let picture = PageItem.Picture(Self.image(), clippingPath: .path(letter))
        save(PageItem(id: "letter", frame: CGRect(x: 70, y: 60, width: 340, height: 360),
                      runaround: Runaround(.clippingPath, outset: 5), content: .picture(picture)), columns: 2, as: "letter")
    }
}
