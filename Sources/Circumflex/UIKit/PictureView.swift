import UIKit

/// A picture on screen, cut to its clipping path.
final class PictureView: ItemView {
    private let image = UIImageView()
    private let outline = MarkLayer()
    private var shown: (picture: PageItem.Picture, size: CGSize)?
    /// What's in the image view, or will be as soon as it's been made.
    private var version: ImageVersion?

    /// How much further ahead than text an image is made ready, in pixels of the screen. It takes longer than a line.
    private static let ahead: CGFloat = 1200

    /// Where images are made. While that's going on, a photograph takes 100 MB, so there are never many at once.
    private static let makers = {
        let makers = OperationQueue()
        makers.maxConcurrentOperationCount = 2
        makers.qualityOfService = .userInitiated
        return makers
    }()

    /// Whether what the clipping path and the box cut away shows too. It has to while the path is being drawn.
    var showsWhole = false { didSet { cut() } }

    override init(_ item: PageItem) {
        super.init(item)
        // Photographs are often far larger than they're shown, and boxes are turned. Both look ragged without this.
        image.layer.minificationFilter = .trilinear
        image.layer.allowsEdgeAntialiasing = true
        addSubview(image)
        registerForTraitChanges(UITraitCollection.systemTraitsAffectingImageLookup) { (view: Self, _) in view.lookAgain() }
    }

    override func show(_ flow: PageFlow, reach: CGFloat, contours: ContourCache, fit: PageFit) {
        outline.contentsScale = fit.density
        let ahead = -Self.ahead / fit.density
        guard let picture = item.picture, fit.shows(extent.insetBy(dx: ahead, dy: ahead)) else {
            // Even in a view that's hidden, an image takes as much memory as all of its pixels need.
            (image.image, version, shown) = (nil, nil, nil)
            return
        }
        let rect = picture.imageRect(in: bounds.size)
        if shown.map({ $0 != (picture, bounds.size) }) ?? true {
            if shown?.picture.image !== picture.image { (image.image, version) = (nil, nil) }
            shown = (picture, bounds.size)
            image.frame = rect
            var scale = CGAffineTransform(scaleX: rect.width, y: rect.height)
            outline.path = picture.clippingPath.flatMap { contours.outline($0, of: picture.image).copy(using: &scale) }
            cut()
        }
        guard version == nil || !fit.isChanging else { return }
        let look = version?.image ?? look(of: picture.image)
        let pixels = CGSize(width: rect.width * fit.density, height: rect.height * fit.density)
        let halvings = ImageVersion.halvings(of: look, covering: pixels)
        if version?.halvings != halvings { prepare(ImageVersion(of: look, halvings: halvings), of: picture.image) }
    }

    /// Has a version of an image made on another thread. Whatever is there now stays until that's done.
    private func prepare(_ version: ImageVersion, of original: UIImage) {
        self.version = version
        // Smart Invert would make a negative of a photograph. What the paper shows through has to change with the paper, though,
        // or a black drawing would end up on black.
        image.accessibilityIgnoresInvertColors = version.image.cgImage?.isOpaque == true
        guard !version.isOriginal else { return image.image = original }
        Self.makers.addOperation { [weak self, weak version] in
            // By the time it's its turn, nobody may want it any more.
            guard let version else { return }
            let made = version.value
            DispatchQueue.main.async { [weak self] in if self?.version === version { self?.image.image = made } }
        }
    }

    /// Whether the image is still being made, and there's no other to be seen until then.
    var isWaiting: Bool { image.image == nil && version != nil }

    /// Waits for the image, if it isn't there yet and can be seen already.
    func finish(_ fit: PageFit) {
        guard isWaiting, fit.seen.intersects(extent) else { return }
        image.image = version?.value
    }

    /// The image as it looks here. It can have other looks in the dark, or for screens with more pixels to a point.
    private func look(of image: UIImage) -> UIImage { image.withConfiguration(traitCollection.imageConfiguration) }

    private func lookAgain() {
        guard let picture = shown?.picture, look(of: picture.image).cgImage !== version?.image.cgImage else { return }
        shown = nil
        canvas?.setNeedsLayout()
    }

    private func cut() {
        clipsToBounds = !showsWhole && item.picture?.scaling == .fill
        image.layer.mask = showsWhole || outline.path == nil ? nil : outline
    }

    override var accessibilityLabel: String? {
        get { item.picture?.image.accessibilityLabel ?? String(localized: "Picture") }
        set {}
    }
}

extension CGImage {
    /// Whether it has no way of saying that any of it can be seen through.
    fileprivate var isOpaque: Bool { [.none, .noneSkipFirst, .noneSkipLast].contains(alphaInfo) }
}
