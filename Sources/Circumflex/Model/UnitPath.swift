import CoreGraphics

/// An outline drawn in the unit square, where (0, 0) is the top left of a picture and (1, 1) its bottom right.
///
/// Because it has no size of its own, one outline fits a picture however it's scaled. Draw one with the initializer
/// that takes a `CGPath`, or build it from its elements.
public struct UnitPath: Hashable, Codable, Sendable {
    public enum Element: Hashable, Codable, Sendable {
        case move(CGPoint)
        case line(CGPoint)
        case quad(CGPoint, control: CGPoint)
        case curve(CGPoint, control1: CGPoint, control2: CGPoint)
        case close
    }

    public var elements: [Element]

    public init(elements: [Element] = []) {
        self.elements = elements
    }

    /// `path` as drawn in `bounds`, scaled so that `bounds` is the unit square.
    public init(_ path: CGPath, in bounds: CGRect) {
        guard bounds.width > 0, bounds.height > 0 else { self.init(); return }
        func unit(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x - bounds.minX) / bounds.width, y: (p.y - bounds.minY) / bounds.height)
        }
        var elements: [Element] = []
        path.applyWithBlock { pointer in
            let element = pointer.pointee, points = element.points
            switch element.type {
            case .moveToPoint: elements.append(.move(unit(points[0])))
            case .addLineToPoint: elements.append(.line(unit(points[0])))
            case .addQuadCurveToPoint: elements.append(.quad(unit(points[1]), control: unit(points[0])))
            case .addCurveToPoint:
                elements.append(.curve(unit(points[2]), control1: unit(points[0]), control2: unit(points[1])))
            case .closeSubpath: elements.append(.close)
            @unknown default: break
            }
        }
        self.init(elements: elements)
    }

    /// The outline stretched over `rect`.
    public func cgPath(in rect: CGRect) -> CGPath {
        func place(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + p.x * rect.width, y: rect.minY + p.y * rect.height)
        }
        let path = CGMutablePath()
        for element in elements {
            switch element {
            case .move(let p): path.move(to: place(p))
            case .line(let p): path.addLine(to: place(p))
            case .quad(let p, let control): path.addQuadCurve(to: place(p), control: place(control))
            case .curve(let p, let control1, let control2):
                path.addCurve(to: place(p), control1: place(control1), control2: place(control2))
            case .close: path.closeSubpath()
            }
        }
        return path
    }

    public static let rectangle = UnitPath(CGPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil),
                                           in: CGRect(x: 0, y: 0, width: 1, height: 1))
    public static let ellipse = UnitPath(CGPath(ellipseIn: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil),
                                         in: CGRect(x: 0, y: 0, width: 1, height: 1))
}
