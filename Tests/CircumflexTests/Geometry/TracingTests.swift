import Testing
import UIKit
@testable import Circumflex

@Suite("Outlines traced from images")
struct TracingTests {
    /// What's drawn in black, on nothing or on a color, in an image as many pixels wide and high as its size.
    private static func image(_ width: CGFloat = 400, _ height: CGFloat = 400, on ground: UIColor? = nil, scale: CGFloat = 1,
                              range: UIGraphicsImageRendererFormat.Range = .standard, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.preferredRange) = (scale, range)
        let size = CGSize(width: width / scale, height: height / scale)
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext
            context.scaleBy(x: 1 / scale, y: 1 / scale)
            if let ground {
                context.setFillColor(ground.cgColor)
                context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
            context.setFillColor(UIColor.black.cgColor)
            draw(context)
        }
    }

    /// Two ways to trace the same shape: drawn on nothing, or on white.
    enum Way: CaseIterable {
        case alphaChannel, nonWhiteAreas

        var ground: UIColor? { self == .alphaChannel ? nil : .white }

        func path(threshold: CGFloat = 0.1, noise: CGFloat = 0.0005, smoothness: CGFloat = 0.003) -> ClippingPath {
            switch self {
            case .alphaChannel: .alphaChannel(threshold: threshold, noise: noise, smoothness: smoothness)
            case .nonWhiteAreas: .nonWhiteAreas(threshold: threshold, noise: noise, smoothness: smoothness)
            }
        }
    }

    private static let shapes: [(name: String, path: UnitPath)] = [
        ("circle", .ellipse), ("ring", Shapes.ring()), ("star", Shapes.star(waist: 0.6)), ("two circles", Shapes.islands),
        ("comb", Shapes.comb()), ("&", Shapes.letter("&")), ("B", Shapes.letter("B")),
    ]

    @Test("The outline of what was drawn comes back, closer than a pixel", arguments: shapes.indices, Way.allCases)
    func accuracy(shape: Int, way: Way) {
        let (name, path) = Self.shapes[shape], pixels = CGRect(x: 0, y: 0, width: 400, height: 400)
        let drawn = path.cgPath(in: pixels.insetBy(dx: 40.3, dy: 33.6)).normalized(using: .winding)
        let image = Self.image(on: way.ground, scale: 2) { context in
            context.addPath(drawn)
            context.fillPath()
        }
        let exact = way.path(threshold: 0.5, smoothness: 0)
        for (path, most, average) in [(exact, 1, 0.25), (way.path(), 2, 0.75)] as [(ClippingPath, CGFloat, CGFloat)] {
            let found = path.outline(of: image).cgPath(in: pixels)
            // What was found is all along what was drawn, and nothing that was drawn is missing.
            for distance in [BruteForce.distance(along: found, to: drawn), BruteForce.distance(along: drawn, to: found)] {
                #expect(distance.most < most && distance.average < average, "\(name), \(path)")
            }
        }
    }

    @Test("An outline has about as few points as someone would have used")
    func fewPoints() {
        let points = ["circle": 20, "star": 14, "comb": 30, "B": 50]
        for (name, path) in Self.shapes {
            guard let most = points[name] else { continue }
            let image = Self.image(1000, 1000) { context in
                context.addPath(path.cgPath(in: CGRect(x: 100, y: 100, width: 800, height: 800)))
                context.fillPath()
            }
            let count = ClippingPath.alphaChannel().outline(of: image).elements.count
            #expect(count <= most, "\(name) has \(count)")
        }
    }

    @Test("A pixel counts once there's enough of it", arguments: [0.05, 0.1, 0.25, 0.5, 0.9, 0.99], Way.allCases)
    func threshold(threshold: CGFloat, way: Way) {
        // There's a little more in every column of pixels than in the one before it.
        let image = Self.image(200, 20, on: way.ground) { context in
            for column in 0..<200 {
                context.setFillColor(UIColor(white: 0, alpha: (CGFloat(column) + 0.5) / 200).cgColor)
                context.fill(CGRect(x: column, y: 0, width: 1, height: 20))
            }
        }
        let bounds = way.path(threshold: threshold).outline(of: image).cgPath(in: Shapes.unit).boundingBoxOfPath
        #expect(abs(bounds.minX - threshold) < 0.01 && bounds.maxX == 1)
    }

    @Test("A color is as far from white as the darkest of its red, green and blue is")
    func colors() {
        func isThere(_ color: UIColor, on ground: UIColor? = nil) -> Bool {
            let image = Self.image(20, 20, on: ground) { context in
                context.setFillColor(color.cgColor)
                context.fill(CGRect(x: 5, y: 5, width: 10, height: 10))
            }
            return !ClippingPath.nonWhiteAreas().outline(of: image).elements.isEmpty
        }
        #expect(isThere(.yellow, on: .white))
        #expect(isThere(UIColor(white: 0.8, alpha: 1), on: .white))
        #expect(!isThere(UIColor(red: 1, green: 1, blue: 0.95, alpha: 1), on: .white))
        // What isn't there is white, and what's half there is halfway to it.
        #expect(isThere(.black))
        #expect(isThere(UIColor(white: 0, alpha: 0.2)))
        #expect(!isThere(UIColor(white: 0, alpha: 0.05)))
        #expect(!isThere(.white))
    }

    @Test("Specks and pinholes are left out, and what's a little larger isn't", arguments: Way.allCases)
    func noise(way: Way) {
        // In 160,000 pixels, one part in 2,000 is 80.
        let image = Self.image(on: way.ground) { context in
            for (x, y, side) in [(100, 100, 200), (10, 10, 8), (40, 10, 11), (120, 120, 8), (150, 120, 11)] {
                context.addRect(CGRect(x: x, y: y, width: side, height: side))
            }
            context.fillPath(using: .evenOdd)
        }
        func isThere(_ x: CGFloat, _ y: CGFloat, _ noise: CGFloat) -> Bool {
            way.path(noise: noise).outline(of: image).cgPath(in: Shapes.unit).contains(CGPoint(x: x / 400, y: y / 400))
        }
        #expect(isThere(200, 200, 0.0005))
        #expect(!isThere(14, 14, 0.0005) && isThere(45, 15, 0.0005), "Specks")
        #expect(isThere(124, 124, 0.0005) && !isThere(155, 125, 0.0005), "Pinholes")
        #expect(isThere(14, 14, 0) && !isThere(124, 124, 0), "All of them count")
        #expect(!isThere(200, 200, 0.5), "Nothing is as large as that")
    }

    @Test("Squares that touch at a corner are one thing if there's enough where they meet", arguments: [(0.4, 1), (0.6, 2)])
    func touching(threshold: CGFloat, count: Int) {
        let image = Self.image(40, 40) { context in
            context.fill([CGRect(x: 5, y: 5, width: 15, height: 15), CGRect(x: 20, y: 20, width: 15, height: 15)])
        }
        let outline = ClippingPath.alphaChannel(threshold: threshold).outline(of: image)
        #expect(outline.elements.filter { $0 == .close }.count == count)
    }

    @Test("An image with something everywhere has exactly the unit rectangle for its outline")
    func opaque() {
        let sizes = (1...7).flatMap { width in (1...7).map { (width, $0) } } + [(400, 3), (3, 400), (300, 199), (1500, 1100)]
        let rough = ClippingPath.alphaChannel(threshold: 1, noise: 0.9, smoothness: 0.2)
        for size in sizes {
            for scale in [1, 3] as [CGFloat] {
                let pixels = CGRect(x: 0, y: 0, width: CGFloat(size.0) * scale, height: CGFloat(size.1) * scale)
                let image = Self.image(pixels.width, pixels.height, scale: scale) { $0.fill(pixels) }
                for path in [.alphaChannel(), .nonWhiteAreas(), rough] {
                    let outline = path.outline(of: image)
                    var corners: [CGPoint] = []
                    for case .move(let point) in outline.elements { corners.append(point) }
                    for case .line(let point) in outline.elements { corners.append(point) }
                    let unit = [CGPoint(x: 0, y: 0), CGPoint(x: 0, y: 1), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 1)]
                    #expect(corners.sorted { ($0.x, $0.y) < ($1.x, $1.y) } == unit, "\(size) at \(scale)")
                    #expect(outline.elements.count == 5 && outline.elements.last == .close, "\(size) at \(scale)")
                }
            }
        }
    }

    @Test("An image with nothing in it has no outline")
    func blank() {
        let clear = [UIImage(), Self.image(1, 1) { _ in }, Self.image(30, 20) { _ in }]
        for image in clear { #expect(ClippingPath.alphaChannel(threshold: 0, noise: 0).outline(of: image).elements.isEmpty) }
        for image in clear + [Self.image(1, 1, on: .white) { _ in }, Self.image(30, 20, on: .white) { _ in }] {
            #expect(ClippingPath.nonWhiteAreas(threshold: 0, noise: 0).outline(of: image).elements.isEmpty)
        }
        // This one is so many points wide that there's no number for it.
        let black = Self.image(9, 9, on: .black) { _ in }.cgImage!
        let endless = UIImage(cgImage: black, scale: .leastNonzeroMagnitude, orientation: .up)
        #expect(ClippingPath.alphaChannel().outline(of: endless).elements.isEmpty)
    }

    @Test("What runs off an image ends at the edge")
    func edges() {
        let image = Self.image { context in
            context.fillEllipse(in: CGRect(x: -100, y: 100, width: 200, height: 200))
            context.fillEllipse(in: CGRect(x: 300, y: 300, width: 200, height: 200))
        }
        let outline = ClippingPath.alphaChannel(threshold: 0.5, smoothness: 0).outline(of: image).cgPath(in: Shapes.unit)
        let bounds = outline.boundingBoxOfPath
        #expect(bounds.minX == 0 && bounds.maxX == 1 && bounds.maxY == 1 && abs(bounds.minY - 0.25) < 0.003)
        for (x, y, isInside) in [(0.0001, 0.5, true), (0.0001, 0.26, true), (0.0001, 0.24, false),
                                 (0.9999, 0.9999, true), (0.77, 0.9999, true), (0.74, 0.9999, false)] {
            #expect(outline.contains(CGPoint(x: x, y: y)) == isInside, "\(x), \(y)")
        }
    }

    /// An L, which looks different whichever way it's turned.
    private static func corner(_ context: CGContext) {
        context.fill([CGRect(x: 20, y: 10, width: 40, height: 90), CGRect(x: 20, y: 70, width: 150, height: 30)])
    }

    /// Whether an outline has in it what can be seen in an image, going by pixels some way from any edge.
    private static func isSame(_ outline: UnitPath, as image: UIImage) -> Bool {
        let side = 100, path = outline.cgPath(in: CGRect(x: 0, y: 0, width: side, height: side))
        var alpha = [UInt8](repeating: 0, count: side * side)
        alpha.withUnsafeMutableBytes { bytes in
            let context = CGContext(data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                                    space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)!
            context.translateBy(x: 0, y: CGFloat(side))
            context.scaleBy(x: 1, y: -1)
            UIGraphicsPushContext(context)
            image.draw(in: CGRect(x: 0, y: 0, width: side, height: side))
            UIGraphicsPopContext()
        }
        let places = stride(from: 2, to: side - 2, by: 3)
        return places.allSatisfy { y in
            places.allSatisfy { x in
                let near = [-2, 0, 2].flatMap { down in [-2, 0, 2].map { alpha[(y + down) * side + x + $0] } }
                guard Set(near).count == 1 else { return true }
                return path.contains(CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)) == (near[0] > 127)
            }
        }
    }

    @Test("An image is traced the way up that it's seen, as photographs from a phone need", arguments: [
        UIImage.Orientation.up, .down, .left, .right, .upMirrored, .downMirrored, .leftMirrored, .rightMirrored,
    ])
    func orientation(orientation: UIImage.Orientation) throws {
        let saved = Self.image(200, 120, Self.corner)
        let image = UIImage(cgImage: try #require(saved.cgImage), scale: 1, orientation: orientation)
        #expect(Self.isSame(ClippingPath.alphaChannel().outline(of: image), as: image))
        // The way it's saved is another outline, unless it's saved the way up that it's seen.
        #expect(Self.isSame(ClippingPath.alphaChannel().outline(of: saved), as: image) == (orientation == .up))
    }

    @Test("It doesn't matter how many pixels there are to a point, or what kind of image it is")
    func kinds() throws {
        let plain = Self.image(200, 120, Self.corner), cgImage = try #require(plain.cgImage)
        let others = [
            Self.image(600, 360, scale: 3) { $0.scaleBy(x: 3, y: 3); Self.corner($0) },
            Self.image(3000, 1800) { $0.scaleBy(x: 15, y: 15); Self.corner($0) },
            Self.image(200, 120, range: .extended, Self.corner),
            UIImage(ciImage: CIImage(cgImage: cgImage)),
            UIImage(data: try #require(plain.pngData()))!,
            plain.withTintColor(.red), plain.withAlignmentRectInsets(UIEdgeInsets(top: 9, left: 9, bottom: 9, right: 9)),
        ]
        for (number, image) in others.enumerated() {
            #expect(Self.isSame(ClippingPath.alphaChannel().outline(of: image), as: plain), "Number \(number)")
        }
        // These have no transparency, so it's only what isn't white that counts.
        let gray = CGContext(data: nil, width: 200, height: 120, bitsPerComponent: 8, bytesPerRow: 0,
                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        gray.setFillColor(gray: 1, alpha: 1)
        gray.fill(CGRect(x: 0, y: 0, width: 200, height: 120))
        gray.draw(cgImage, in: CGRect(x: 0, y: 0, width: 200, height: 120))
        let white = Self.image(200, 120, on: .white, Self.corner), jpeg = UIImage(data: white.jpegData(compressionQuality: 0.9)!)!
        for (number, image) in [white, UIImage(cgImage: gray.makeImage()!), jpeg].enumerated() {
            #expect(Self.isSame(ClippingPath.nonWhiteAreas().outline(of: image), as: plain), "Number \(number)")
        }
    }

    @Test("A small symbol is traced as finely as a large one")
    func symbols() throws {
        let symbol = try #require(UIImage(systemName: "arrow.turn.up.right"))
        let larger = try #require(symbol.applyingSymbolConfiguration(.init(pointSize: 400)))
        let (small, large) = (ClippingPath.alphaChannel().outline(of: symbol), ClippingPath.alphaChannel().outline(of: larger))
        #expect(Self.isSame(small, as: larger))
        // They don't have quite the same proportions, but a pixel of the small one would be 20 of these.
        let pixels = CGRect(x: 0, y: 0, width: 400, height: 400)
        #expect(BruteForce.distance(along: small.cgPath(in: pixels), to: large.cgPath(in: pixels)).average < 3)
    }

    @Test("An image of nothing but noise is traced as well", .timeLimit(.minutes(5)))
    func nothingButNoise() {
        var dice = Dice(1)
        let image = Self.image { context in
            for pixel in 0..<400 * 400 where dice.isLucky(0.5) {
                context.fill(CGRect(x: pixel % 400, y: pixel / 400, width: 1, height: 1))
            }
        }
        let outline = ClippingPath.alphaChannel(noise: 0, smoothness: 0).outline(of: image)
        #expect(!outline.elements.isEmpty)
        #expect(Shapes.unit.insetBy(dx: -0.01, dy: -0.01).contains(outline.cgPath(in: Shapes.unit).boundingBoxOfPath))
        for bad in [-1, .nan, .infinity] as [CGFloat] {
            _ = ClippingPath.alphaChannel(threshold: bad, noise: bad, smoothness: bad).outline(of: image)
        }
    }
}
