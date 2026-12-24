import Circumflex
import UIKit

/// The Moon a few days old, with the Sun on its right.
enum Moon {
    /// How far the line between night and day has come, as a part of the way from the middle to the edge.
    private static let terminator: CGFloat = 0.72

    /// The part of the disc that has no light on it.
    static let dark = UnitPath(
        .drawn { path in
            path.move(to: CGPoint(x: 0, y: -1))
            path.addArc(center: .zero, radius: 1, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: true)
            for step in 1..<48 {
                let angle = .pi / 2 - .pi * CGFloat(step) / 48
                path.addLine(to: CGPoint(x: terminator * cos(angle), y: sin(angle)))
            }
            path.closeSubpath()
        }, in: CGRect(x: -1, y: -1, width: 2, height: 2))

    /// A ball with hills and craters on it, lit from one side. What has no light on it is clear, for the words behind it.
    static let image: UIImage = {
        let image = UIImage(resource: .moon)
        image.accessibilityLabel = "The Moon, with the Sun on its right edge"
        return image
    }()
}
