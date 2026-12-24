import UIKit
@testable import Circumflex

/// Numbers and boxes for tests of touching the page, which are the same every time for the same seed.
struct TouchSample: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: Int) { state = UInt64(truncatingIfNeeded: seed) &* 0x9E37_79B9_7F4A_7C15 }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func number(_ range: ClosedRange<CGFloat>) -> CGFloat { .random(in: range, using: &self) }

    mutating func point(in rect: CGRect) -> CGPoint {
        CGPoint(x: number(rect.minX...rect.maxX), y: number(rect.minY...rect.maxY))
    }

    /// A box somewhere on a page of 600 by 800, turned any way.
    mutating func box(_ id: String = "box", sides: ClosedRange<CGFloat> = 60...300) -> PageItem {
        let size = CGSize(width: number(sides), height: number(sides))
        let center = point(in: CGRect(x: 100, y: 100, width: 400, height: 600))
        let frame = CGRect(x: center.x - size.width / 2, y: center.y - size.height / 2, width: size.width, height: size.height)
        return .picture(id, Picture(UIImage()), frame: frame, rotation: number(-.pi ... .pi))
    }

    static let pageSize = CGSize(width: 600, height: 800)
}

extension PageItem {
    /// Where a place in the box is on the page, worked out with sines and cosines rather than the package's transforms. The
    /// box runs from -1 to 1 each way.
    func place(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        let across = x * frame.width / 2, down = y * frame.height / 2
        return CGPoint(x: frame.midX + across * cos(rotation) - down * sin(rotation),
                       y: frame.midY + across * sin(rotation) + down * cos(rotation))
    }
}

func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat { hypot(a.x - b.x, a.y - b.y) }
