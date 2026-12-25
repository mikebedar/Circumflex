import UIKit

extension PageItem {
    /// An image in a box, and the part of it that shows.
    public struct Picture: Equatable, Sendable {
        public enum Scaling: Hashable, Sendable, CaseIterable {
            /// All of the image, as large as the box allows.
            case fit
            /// The image covers the box, and what hangs over the edges is cut off.
            case fill
            /// The image is pulled to the box's shape.
            case stretch
        }

        public var image: UIImage
        public var scaling: Scaling
        /// The outline outside which the image doesn't show. `nil` shows all of it.
        public var clippingPath: ClippingPath?

        public init(_ image: UIImage, scaling: Scaling = .fit, clippingPath: ClippingPath? = nil) {
            self.image = image
            self.scaling = scaling
            self.clippingPath = clippingPath
        }

        /// Where the image lies in a box of `size`. An outline's unit square is this rectangle, not the box.
        public func imageRect(in size: CGSize) -> CGRect {
            let box = CGRect(origin: .zero, size: size), image = image.size
            guard scaling != .stretch, image.width > 0, image.height > 0 else { return box }
            let across = size.width / image.width, down = size.height / image.height
            let scale = scaling == .fit ? min(across, down) : max(across, down)
            let width = image.width * scale, height = image.height * scale
            return CGRect(x: box.midX - width / 2, y: box.midY - height / 2, width: width, height: height)
        }

        /// Images are compared by identity, which is cheap enough to do on every frame of a drag.
        public static func == (a: Picture, b: Picture) -> Bool {
            a.image === b.image && a.scaling == b.scaling && a.clippingPath == b.clippingPath
        }
    }
}
