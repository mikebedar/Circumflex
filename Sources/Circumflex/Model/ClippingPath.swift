import CoreGraphics

/// Where a picture's outline comes from: drawn by hand, or traced from the picture itself.
///
/// A picture can be clipped to one (``Picture/clippingPath``), and text can follow one (``Runaround/Shape``). It can be any
/// shape at all: curved, hollow, in several pieces, or crossing itself.
public enum ClippingPath: Hashable, Sendable {
    /// An outline you drew, in the picture's unit square. What's inside it is what UIKit would fill, so a loop within another
    /// is a hole if it runs the other way around. If yours was made for the even-odd rule, pass it through
    /// `CGPath.normalized(using: .evenOdd)` first and it will look the same here.
    ///
    /// Text can follow any of them but the wildest scribble. Once its lines cross each other about 100,000 times, as a thousand
    /// lines drawn at random do, text takes the whole box around them for solid.
    case path(UnitPath)
    /// Traced around the parts of the picture that aren't transparent.
    case alphaChannel(Tracing = Tracing())
    /// Traced around the parts of the picture that aren't white, for one photographed on a white background.
    case nonWhiteAreas(Tracing = Tracing())

    /// The largest ellipse that fits the picture.
    public static let ellipse = ClippingPath.path(.ellipse)

    /// How an outline is traced from a picture's pixels.
    public struct Tracing: Hashable, Codable, Sendable {
        /// How much of a pixel must be there for it to count, from 0 to 1: its opacity when tracing the alpha channel, or
        /// how far it is from white when tracing non-white areas.
        public var threshold: CGFloat
        /// Specks and pinholes that cover less than this fraction of the picture are ignored.
        public var noise: CGFloat
        /// How far the outline may stray from the pixels to be simpler, as a fraction of the picture's longer side.
        public var smoothness: CGFloat

        public init(threshold: CGFloat = 0.1, noise: CGFloat = 0.0005, smoothness: CGFloat = 0.003) {
            self.threshold = threshold
            self.noise = noise
            self.smoothness = smoothness
        }
    }
}
