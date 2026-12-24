import UIKit
@testable import Circumflex

/// Pictures drawn for the tests, each of which knows the outline of what's on it. That's how a test can tell whether text
/// follows a traced picture without tracing it.
struct Artwork: Sendable {
    let image: UIImage
    /// The outline of what's drawn, in the picture's unit square.
    let outline: UnitPath
    let isOnPaper: Bool

    /// Black shapes on nothing.
    static let disc = Artwork(.ellipse)
    static let ring = Artwork(.ring)
    static let pear = Artwork(.pear, size: CGSize(width: 240, height: 320))
    /// Dark shapes on white paper, with no transparency at all.
    static let discOnWhite = Artwork(.ellipse, paper: .white)
    static let pearOnWhite = Artwork(.pear, size: CGSize(width: 240, height: 320), paper: .white)
    /// A disc with specks of dust around it and pinholes in it, all much smaller than a tracing should notice.
    static let dustyDisc = Artwork(.ellipse, size: CGSize(width: 400, height: 400)) { context in
        for x in stride(from: 10, to: 400, by: 38) {
            for y in stride(from: 10, to: 400, by: 38) {
                let speck = CGRect(x: x, y: y, width: 3, height: 3), distance = hypot(Double(x) - 200, Double(y) - 200)
                if distance > 210 { context.fill(speck) } else if distance < 190 { context.clear(speck) }
            }
        }
    }
    /// A plain gray rectangle, the shape of a photograph.
    static let photograph = Artwork(.rectangle, size: CGSize(width: 300, height: 200), ink: .gray)
    /// Nothing at all, on nothing and on white paper.
    static let blank = Artwork(UnitPath())
    static let blankPaper = Artwork(UnitPath(), paper: .white)

    /// Shapes that are hard to trace, black on nothing and dark on white paper.
    static let cutOut = shapes { Artwork($0, size: CGSize(width: 400, height: 400)) }
    static let onPaper = shapes { Artwork($0, size: CGSize(width: 400, height: 400), ink: .darkGray, paper: .white) }

    private static func shapes(_ draw: (UnitPath) -> Artwork) -> [String: Artwork] {
        let names = ["comb", "scatter", "spiral", "letters(\"&\")", "letters(\"Fjord\")"]
        return Dictionary(uniqueKeysWithValues: names.map { ($0, draw(UnitPath.named[$0]!)) })
    }

    /// By the code that makes them.
    static let named: [String: Artwork] = {
        var named = ["disc": disc, "ring": ring, "pear": pear, "discOnWhite": discOnWhite, "pearOnWhite": pearOnWhite,
                     "dustyDisc": dustyDisc, "photograph": photograph, "blank": blank, "blankPaper": blankPaper]
        for (name, artwork) in cutOut { named["cutOut[\(name.debugDescription)]!"] = artwork }
        for (name, artwork) in onPaper { named["onPaper[\(name.debugDescription)]!"] = artwork }
        return named
    }()

    /// What tracing an image ought to find. When it's on paper, none of it is transparent.
    static func outline(of image: UIImage, by path: ClippingPath) -> UnitPath {
        guard let artwork = named.values.first(where: { $0.image === image }) else { return .rectangle }
        if case .alphaChannel = path, artwork.isOnPaper { return .rectangle }
        return artwork.outline
    }

    init(_ outline: UnitPath, size: CGSize = CGSize(width: 240, height: 240), ink: UIColor = .black, paper: UIColor = .clear,
         retouch: (CGContext) -> Void = { _ in }) {
        self.outline = outline
        isOnPaper = paper != .clear
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = isOnPaper
        image = UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            let context = renderer.cgContext, all = CGRect(origin: .zero, size: size)
            context.setFillColor(paper.cgColor)
            context.fill(all)
            context.setFillColor(ink.cgColor)
            context.addPath(outline.cgPath(in: all))
            context.fillPath(using: .winding)
            retouch(context)
        }
    }
}

extension UnitPath {
    private static let unit = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// An ellipse with another half its size cut out of the middle. The two run in opposite directions, so it has a hole
    /// whichever way you look for one.
    static let ring: UnitPath = {
        let path = UIBezierPath(ovalIn: unit)
        path.append(UIBezierPath(ovalIn: unit.insetBy(dx: 0.25, dy: 0.25)).reversing())
        return UnitPath(path.cgPath, in: unit)
    }()

    /// Narrow at the top, wide at the bottom, and curved all the way around.
    static let pear: UnitPath = {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0.5, y: 0))
        for (end, first, second) in [
            (CGPoint(x: 0.98, y: 0.7), CGPoint(x: 0.75, y: 0.02), CGPoint(x: 0.6, y: 0.4)),
            (CGPoint(x: 0.5, y: 1), CGPoint(x: 1.02, y: 0.9), CGPoint(x: 0.8, y: 1)),
            (CGPoint(x: 0.02, y: 0.7), CGPoint(x: 0.2, y: 1), CGPoint(x: -0.02, y: 0.9)),
            (CGPoint(x: 0.5, y: 0), CGPoint(x: 0.4, y: 0.4), CGPoint(x: 0.25, y: 0.02)),
        ] { path.addCurve(to: end, controlPoint1: first, controlPoint2: second) }
        path.close()
        return UnitPath(path.cgPath, in: unit)
    }()

    static let triangle = polygon([CGPoint(x: 0.5, y: 0), CGPoint(x: 1, y: 1), CGPoint(x: 0, y: 1)])

    /// Five points, with deep notches between them.
    static let star = polygon((0..<10).map { corner in
        let angle = CGFloat(corner) / 10 * 2 * .pi - .pi / 2, reach = corner.isMultiple(of: 2) ? 0.5 : 0.2
        return CGPoint(x: 0.5 + cos(angle) * reach, y: 0.5 + sin(angle) * reach)
    })

    /// By the code that makes them.
    static let named: [String: UnitPath] = {
        var named = ["ellipse": ellipse, "rectangle": rectangle, "ring": ring, "solidRing": solidRing, "pear": pear,
                     "triangle": triangle, "star": star, "spiral": spiral, "comb": comb, "rake": rake, "scatter": scatter,
                     "coast": coast]
        for number in 0..<64 { named["odd(\(number))"] = odd(number) }
        for letters in ["B", "g", "&", "@", "%", "é", "W8", "Fjord"] {
            named["letters(\"\(letters)\")"] = UnitPath.letters(letters)
        }
        return named
    }()

    static func polygon(_ corners: [CGPoint]) -> UnitPath {
        UnitPath(elements: corners.enumerated().map { $0.offset == 0 ? .move($0.element) : .line($0.element) } + [.close])
    }
}
