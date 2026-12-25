import SwiftUI

/// A box on a page, holding text or a picture.
public struct PageItem: Identifiable, Equatable, Sendable {
    public typealias ID = String

    public enum Content: Equatable, Sendable {
        case text(TextFrame)
        case picture(Picture)
    }

    public let id: ID
    /// The box on the page, before it's turned.
    public var frame: CGRect
    /// How far the box is turned clockwise about its center.
    public var rotation: Angle
    /// How text behind the item flows around it. `nil` lets text run straight on underneath.
    public var runaround: Runaround?
    public var content: Content

    public init(id: ID = UUID().uuidString, frame: CGRect, rotation: Angle = .zero, runaround: Runaround? = nil,
                content: Content) {
        self.id = id
        self.frame = frame
        self.rotation = rotation
        self.runaround = runaround
        self.content = content
    }

    /// A box for text. The text itself is a ``PageStory`` that names this item in its ``PageStory/frames``.
    public static func text(id: ID = UUID().uuidString, frame: CGRect, rotation: Angle = .zero, columns: Int = 1,
                            gutter: CGFloat = 14, insets: Edges = 0, shape: UnitPath = .rectangle,
                            runaround: Runaround? = nil) -> PageItem {
        PageItem(id: id, frame: frame, rotation: rotation, runaround: runaround,
                 content: .text(TextFrame(columns: columns, gutter: gutter, insets: insets, shape: shape)))
    }

    /// A picture that text behind it flows around. Unless you say otherwise it follows the picture's clipping path, or its
    /// box when it has none.
    public static func picture(id: ID = UUID().uuidString, image: UIImage, frame: CGRect, rotation: Angle = .zero,
                               scaling: Picture.Scaling = .fit, clippingPath: ClippingPath? = nil,
                               runaround: Runaround? = Runaround(.clippingPath)) -> PageItem {
        PageItem(id: id, frame: frame, rotation: rotation, runaround: runaround,
                 content: .picture(Picture(image, scaling: scaling, clippingPath: clippingPath)))
    }

    /// The item's text frame, or `nil` if it's a picture. Setting it to `nil` does nothing.
    public var textFrame: TextFrame? {
        get { if case .text(let frame) = content { frame } else { nil } }
        set { if let newValue, case .text = content { content = .text(newValue) } }
    }

    /// The item's picture, or `nil` if it holds text. Setting it to `nil` does nothing.
    public var picture: Picture? {
        get { if case .picture(let picture) = content { picture } else { nil } }
        set { if let newValue, case .picture = content { content = .picture(newValue) } }
    }

    /// From the item's own coordinates, whose origin is its top left corner however it's turned, to the page's.
    ///
    /// The lines and columns of a ``FrameFlow`` are in a frame's own coordinates, so this is how to find them on the page.
    public var transform: CGAffineTransform { placement.toPage }

    var radians: CGFloat {
        get { rotation.radians }
        set { rotation = .radians(newValue) }
    }

    /// The box in the item's own coordinates, which start at its top left. A frame that's inside out, with a width or a height
    /// below zero, is the same box as it is the right way around.
    var box: CGRect { CGRect(origin: .zero, size: frame.standardized.size) }
}
