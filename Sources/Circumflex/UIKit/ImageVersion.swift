import Synchronization
import UIKit

/// An image with no more pixels than the screen has any use for.
///
/// A photograph has many times as many. Unpacking them all holds an app up for a tenth of a second, and from then on they take
/// 50 MB of memory for as long as there's the image. So it's drawn again, halved as often as nobody can see it. That takes a
/// while too, but it can be done on any thread, and it leaves the image packed.
final class ImageVersion: Sendable {
    /// The image that it's a version of.
    let image: UIImage
    /// How often the image's width and height are halved.
    let halvings: Int
    /// Whether it's the image itself, because there's nothing to be gained or because it wouldn't look the same any more.
    let isOriginal: Bool
    private let made = Mutex<UIImage?>(nil)

    init(of image: UIImage, halvings: Int) {
        (self.image, self.halvings) = (image, halvings)
        // Less than a megabyte is there at once. So is what an app has drawn itself, as only files have to be unpacked.
        let isSmall = image.size.width * image.size.height * image.scale * image.scale < 250_000
        let isUnpacked = image.cgImage?.utType == nil
        isOriginal = isSmall || isUnpacked || !image.isJustPixels
    }

    /// How often an image can be halved and still have a pixel for every one that it covers on the screen.
    static func halvings(of image: UIImage, covering pixels: CGSize) -> Int {
        let spare = min(image.size.width * image.scale / max(1, pixels.width),
                        image.size.height * image.scale / max(1, pixels.height))
        return spare >= 2 ? Int(log2(spare)) : 0
    }

    /// The version, ready to be shown. Whoever asks for it first makes it, and anybody else has to wait until it's done.
    var value: UIImage {
        made.withLock { made in
            let value = made ?? (isOriginal ? image : drawn())
            made = value
            return value
        }
    }

    private func drawn() -> UIImage {
        let part = image.scale / CGFloat(1 << halvings)
        // In whole pixels, or there would only be half of the last ones.
        let size = CGSize(width: (image.size.width * part).rounded(.up), height: (image.size.height * part).rounded(.up))
        func draw(_ image: UIImage, _ format: UIGraphicsImageRendererFormat) -> UIImage {
            format.scale = 1
            return UIGraphicsImageRenderer(size: size, format: format).image { context in
                context.cgContext.interpolationQuality = .high
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }
        // Any colors but UIKit's own would have to be converted before they're shown, and that happens on the main thread. It's
        // quicker once there are fewer pixels.
        let format = image.imageRendererFormat
        let isFine = image.cgImage.map { $0.bitsPerComponent > 8 || $0.colorSpace?.isWideGamutRGB == true } == true
        format.preferredRange = isFine ? .extended : .standard
        let small = halvings == 0 ? image : draw(image, image.imageRendererFormat)
        return draw(small, format).withRenderingMode(image.renderingMode)
    }
}

extension UIImage {
    /// Whether it's the same image when it's drawn with fewer pixels.
    ///
    /// It isn't if it's tinted, moves, stretches in some places only, is a drawing that's sharp at any size, or is turned around
    /// for languages that are read from right to left. There's no asking an image about most of that, but none of those is equal
    /// to an image that's made of nothing but its pixels.
    fileprivate var isJustPixels: Bool {
        guard let cgImage, !isHighDynamicRange else { return false }
        let bare = UIImage(cgImage: cgImage, scale: scale, orientation: imageOrientation).withRenderingMode(renderingMode)
        // One that was looked up by its name isn't equal to it either, but it has no name once anything about it has been set.
        return withAlignmentRectInsets(alignmentRectInsets) == configuration.map(bare.withConfiguration) ?? bare
    }
}
