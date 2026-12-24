import UIKit

extension Amphora {
    /// The jar with nothing behind it.
    static let image = UIImage.drawn("A Greek jar with two handles", size) { draw(in: $0) }
    /// The jar as it would be photographed for a catalog, on white.
    static let onWhite = UIImage.drawn("A Greek jar on white", size, on: .white) { draw(in: $0) }
    /// The painting on the front, close to.
    static let detail = UIImage.drawn("An ampersand painted on a jar", CGSize(width: 560, height: 560), on: .black) { context in
        context.translateBy(x: -100, y: -330)
        draw(in: context)
    }
}

extension Pear {
    static let image = UIImage.drawn("A pear with a leaf on its stalk", size) { draw(in: $0) }
}

extension Spectacles {
    static let image = UIImage.drawn("Reading glasses", size) { draw(in: $0) }
}

extension FallenPears {
    static let image = UIImage.drawn("Two pears and a leaf", size) { draw(in: $0) }
}

extension JarOnShelf {
    static let image = UIImage.drawn("A Greek jar on a shelf", size, on: .black) { draw(in: $0) }
}

extension UIImage {
    /// The rim of a plate, for text to go inside. There's nothing in the middle of it, because it lies on top of the text.
    static let plate = UIImage.drawn("The rim of a plate", CGSize(width: 538, height: 416)) { context in
        context.setStrokeColor(UIColor.clay.cgColor)
        context.setLineWidth(5)
        context.strokeEllipse(in: CGRect(x: 4, y: 4, width: 530, height: 408))
        context.setLineWidth(1.5)
        context.strokeEllipse(in: CGRect(x: 16, y: 16, width: 506, height: 384))
    }

    /// One color, to be pulled to whatever size it's needed in.
    static func plain(_ color: UIColor, _ label: String = "Paper") -> UIImage {
        .drawn(label, CGSize(width: 1, height: 1), on: color) { _ in }
    }

    /// A picture drawn in code, on a color or on nothing. Its label says what's in it to someone who can't see it.
    static func drawn(_ label: String, _ size: CGSize, on background: UIColor? = nil, _ draw: (CGContext) -> Void) -> UIImage {
        let image = drawn(size, on: background, draw)
        image.accessibilityLabel = label
        return image
    }

    /// The same without a label, which only the main thread can give it.
    nonisolated static func drawn(_ size: CGSize, on background: UIColor? = nil, _ draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = background != nil
        return UIGraphicsImageRenderer(size: size, format: format).image { renderer in
            if let background {
                background.setFill()
                renderer.fill(CGRect(origin: .zero, size: size))
            }
            draw(renderer.cgContext)
        }
    }
}
