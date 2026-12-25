import CoreImage
import Testing
import UIKit
@testable import Circumflex

/// Text follows what's in a picture and not the box it's in, wherever its outline comes from.
@Suite("Clipping paths")
struct ClippingPathAcceptance {
    private static let place = CGRect(x: 130, y: 110, width: 280, height: 280)
    private static let outset: CGFloat = 10

    /// A picture over one wide column. The text is justified, so every line shows where its room begins and ends.
    private static func page(_ image: UIImage, _ path: ClippingPath?, _ shape: Runaround.Shape = .clippingPath) -> PageLayout {
        let text = Sample.text(Copy.english(420, seed: 11, paragraphs: 1).text.string) { $0.alignment = .justified }
        let picture = PageItem.picture(id: "picture", image: image, frame: place, scaling: .stretch, clippingPath: path,
                                       runaround: Runaround(shape, outset: Edges(outset)))
        return .filled(with: text, width: 540, height: 500, wrapping: TextWrapping(spreadsLetters: true), under: [picture])
    }

    /// How far the text is from an outline on each side of it, for every line that has text on both. A single word doesn't have
    /// to reach as far as it could, so `nil` stands for that.
    private static func distances(from outline: UnitPath, in flow: PageFlow) -> [(line: CGRect, distance: CGFloat?)] {
        let lines = flow.stories[0].lines, edge = outline.edge(in: place)
        return zip(lines, lines.dropFirst()).filter { $0.rect.minY == $1.rect.minY }.flatMap { left, right in
            let isStretched = left.text.trimmingCharacters(in: .whitespaces).contains(" ")
            return [(left.rect, isStretched ? edge.distance(to: left.rect) : nil), (right.rect, edge.distance(to: right.rect))]
        }
    }

    /// Checks that text goes right up to an outline on every line beside it: no further from it than the outset, and no nearer.
    private static func expectText(in flow: PageFlow, toFollow outline: UnitPath, within tolerance: CGFloat,
                                   sourceLocation: SourceLocation = #_sourceLocation) {
        let distances = distances(from: outline, in: flow), heights = outline.edge(in: place).map(\.0.y)
        let height = heights.max()! - heights.min()!
        // A line that only just meets it at the top or the bottom may be one that it isn't in the way of.
        #expect(CGFloat(distances.count) >= 2 * (height / 15.9).rounded(.down),
                "there are only \(distances.count) pieces of text beside it", sourceLocation: sourceLocation)
        for case (let line, let distance?) in distances {
            #expect(abs(distance - outset) < tolerance, "the text at \(line) is \(distance) from the outline",
                    sourceLocation: sourceLocation)
        }
    }

    // MARK: The outline and not the box

    /// Each kind of clipping path, with how exact it can be: a traced outline is only as good as its pixels.
    @Test("Text follows a round picture around, and gets much closer to it than to its box",
          arguments: [(.disc, .ellipse, 0.2), (.disc, .path(.circle), 0.2), (.disc, .alphaChannel(), 1.5),
                      (.discOnWhite, .nonWhiteAreas(), 1.5)] as [(Artwork, ClippingPath, CGFloat)])
    func circle(artwork: Artwork, path: ClippingPath, tolerance: CGFloat) {
        Self.expectText(in: proofread(Self.page(artwork.image, path)), toFollow: .ellipse, within: tolerance)
        // What's added to a box doesn't round its corners.
        let boxed = Self.distances(from: .ellipse, in: proofread(Self.page(artwork.image, path, .box)))
        let box = Self.place.insetBy(dx: -Self.outset, dy: -Self.outset)
        #expect(boxed.allSatisfy { line, distance in
            distance == nil || abs(line.maxX - box.minX) < 0.1 || abs(line.minX - box.maxX) < 0.1
        })
        #expect(boxed.contains { $0.distance ?? 0 > 60 })
    }

    @Test("An outline that's traced is as good as one that's drawn, whatever the shape, and dust makes no difference", arguments: [
        (.pear, .alphaChannel()), (.pearOnWhite, .nonWhiteAreas()), (.dustyDisc, .alphaChannel()),
        (Artwork(.star, size: CGSize(width: 400, height: 400)), .alphaChannel()),
        (Artwork(.star, size: CGSize(width: 400, height: 400), ink: .orange, paper: .white), .nonWhiteAreas()),
    ] as [(Artwork, ClippingPath)])
    func traced(artwork: Artwork, path: ClippingPath) {
        for (path, tolerance) in [(.path(artwork.outline), 0.2), (path, 1.75)] as [(ClippingPath, CGFloat)] {
            let flow = PageComposer().compose(Self.page(artwork.image, path))
            Self.expectText(in: flow, toFollow: artwork.outline, within: tolerance)
        }
    }

    // MARK: How it's traced

    /// Solid in the middle and fading evenly to nothing at the edge, or to the white of the paper.
    private static func fading(to paper: UIColor) -> UIImage {
        Artwork(UnitPath(), size: CGSize(width: 400, height: 400), paper: paper) { context in
            let isClear = paper == .clear, space = CGColorSpace(name: CGColorSpace.sRGB)!
            let colors = [CGColor(colorSpace: space, components: [0, 0, 0, 1])!,
                           CGColor(colorSpace: space, components: isClear ? [0, 0, 0, 0] : [1, 1, 1, 1])!]
            let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: [0, 1])!
            let middle = CGPoint(x: 200, y: 200)
            context.drawRadialGradient(gradient, startCenter: middle, startRadius: 0, endCenter: middle, endRadius: 200,
                                       options: [])
        }.image
    }

    @Test("The threshold says how much of a pixel has to be there, or how far from white it has to be",
          arguments: [0.1, 0.35, 0.8] as [CGFloat])
    func threshold(threshold: CGFloat) {
        let unit = CGRect(x: 0, y: 0, width: 1, height: 1)
        let circle = UnitPath(CGPath(ellipseIn: unit.insetBy(dx: threshold / 2, dy: threshold / 2), transform: nil), in: unit)
        let paths: [(UIColor, ClippingPath)] = [(.clear, .alphaChannel(threshold: threshold)),
                                                (.white, .nonWhiteAreas(threshold: threshold))]
        for (paper, path) in paths {
            let flow = PageComposer().compose(Self.page(Self.fading(to: paper), path))
            Self.expectText(in: flow, toFollow: circle, within: 2)
        }
    }

    @Test("Specks keep text away only if they're not too small to matter")
    func noise() {
        let specks = [(60, 70), (330, 90), (200, 210), (90, 320), (310, 350)].map { CGRect(x: $0, y: $1, width: 4, height: 4) }
        let image = Artwork(UnitPath(), size: CGSize(width: 400, height: 400)) { $0.fill(specks) }.image
        let bare = PageComposer().compose(Self.page(image, .path(UnitPath())))
        #expect(PageComposer().compose(Self.page(image, .alphaChannel())).differences(from: bare).isEmpty)
        let lines = PageComposer().compose(Self.page(image, .alphaChannel(noise: 0))).stories[0].lines
        let toPage = CGAffineTransform(translationX: Self.place.minX, y: Self.place.minY).scaledBy(x: 0.7, y: 0.7)
        for speck in specks {
            // Text has to be the outset away from each of them, and it's there on both sides.
            let speck = speck.applying(toPage)
            let clear = speck.insetBy(dx: 1 - Self.outset, dy: 0)
            #expect(!lines.contains { $0.rect.intersects(clear) }, "there's text beside the speck at \(speck)")
            for side in [clear.minX - 6, clear.maxX + 6] {
                #expect(lines.contains { $0.rect.contains(CGPoint(x: side, y: speck.midY)) })
            }
        }
    }

    /// Phones store a photograph the way the camera was held, with a note of how to turn it.
    @Test("It's traced the way it looks, however it's stored", arguments: [
        "up", "down", "left", "right", "upMirrored", "downMirrored", "leftMirrored", "rightMirrored",
        "@3x", "Core Image", "wide color",
    ])
    func stored(how: String) {
        let upright = Artwork.pearOnWhite.image
        let turns: [String: (UIImage.Orientation, back: UIImage.Orientation)] = [
            "up": (.up, .up), "down": (.down, .down), "left": (.left, .right), "right": (.right, .left),
            "upMirrored": (.upMirrored, .upMirrored), "downMirrored": (.downMirrored, .downMirrored),
            "leftMirrored": (.leftMirrored, .leftMirrored), "rightMirrored": (.rightMirrored, .rightMirrored),
        ]
        func redrawn(_ image: UIImage, _ range: UIGraphicsImageRendererFormat.Range = .standard) -> UIImage {
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            format.preferredRange = range
            return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in image.draw(at: .zero) }
        }
        let image: UIImage
        if let (orientation, back) = turns[how] {
            let turned = redrawn(UIImage(cgImage: upright.cgImage!, scale: 1, orientation: back))
            image = UIImage(cgImage: turned.cgImage!, scale: 1, orientation: orientation)
        } else {
            image = switch how {
            case "@3x": UIImage(cgImage: upright.cgImage!, scale: 3, orientation: .up)
            case "Core Image": UIImage(ciImage: CIImage(cgImage: upright.cgImage!))
            default: redrawn(upright, .extended)
            }
        }
        #expect(image.size.width / image.size.height == upright.size.width / upright.size.height)
        Self.expectText(in: PageComposer().compose(Self.page(image, .nonWhiteAreas())), toFollow: .pear, within: 1.75)
    }

    // MARK: When it changes

    /// An outline that's traced is kept, and it must never be taken for another picture's, even one in the same place in memory.
    @Test("Every picture gets its own outline, however quickly one follows another")
    func shortLived() {
        let composer = PageComposer(), shapes = [Artwork.disc, .pear, .blank, .ring].map { $0.outline }
        let expected = shapes.map { PageComposer().compose(Self.page(Artwork($0).image, .alphaChannel())) }
        for number in 0..<(isLong ? 120 : 40) {
            autoreleasepool {
                let shape = (number * 7 + number / 4) % shapes.count, image = Artwork(shapes[shape]).image
                let differences = composer.compose(Self.page(image, .alphaChannel())).differences(from: expected[shape])
                #expect(differences.isEmpty, "picture \(number): \(differences.first ?? "")")
            }
        }
    }
}

private extension UnitPath {
    /// The same circle as `ellipse`, made some other way.
    static let circle: UnitPath = {
        let path = UIBezierPath(arcCenter: CGPoint(x: 70, y: 70), radius: 20, startAngle: 1, endAngle: 1 + 2 * .pi, clockwise: true)
        return UnitPath(path.cgPath, in: CGRect(x: 50, y: 50, width: 40, height: 40))
    }()

    /// Its edge when it's stretched over a rectangle, as short straight lines.
    func edge(in rect: CGRect) -> [(CGPoint, CGPoint)] {
        var edge: [(CGPoint, CGPoint)] = [], start = CGPoint.zero, last = CGPoint.zero
        cgPath(in: rect).flattened(threshold: 0.02).applyWithBlock { element in
            switch element.pointee.type {
            case .moveToPoint: (start, last) = (element.pointee.points[0], element.pointee.points[0])
            case .closeSubpath: edge.append((last, start))
            default: edge.append((last, element.pointee.points[0])); last = element.pointee.points[0]
            }
        }
        return edge
    }
}

private extension [(CGPoint, CGPoint)] {
    /// How far a rectangle is from the nearest of these lines. It's assumed not to cross any.
    func distance(to rect: CGRect) -> CGFloat {
        func distance(_ point: CGPoint, _ line: (CGPoint, CGPoint)) -> CGFloat {
            let along = CGVector(dx: line.1.x - line.0.x, dy: line.1.y - line.0.y)
            let length = along.dx * along.dx + along.dy * along.dy
            let reach = (point.x - line.0.x) * along.dx + (point.y - line.0.y) * along.dy
            let part = length > 0 ? Swift.max(0, Swift.min(1, reach / length)) : 0
            return hypot(point.x - line.0.x - part * along.dx, point.y - line.0.y - part * along.dy)
        }
        let corners = [rect.minX, rect.maxX].flatMap { x in [rect.minY, rect.maxY].map { CGPoint(x: x, y: $0) } }
        return map { line in
            let ends = [line.0, line.1].map {
                hypot(Swift.max(rect.minX - $0.x, 0, $0.x - rect.maxX), Swift.max(rect.minY - $0.y, 0, $0.y - rect.maxY))
            }
            return Swift.min(ends.min()!, corners.map { distance($0, line) }.min()!)
        }.min() ?? .infinity
    }
}
