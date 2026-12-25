import ImageIO
import Metal
import UIKit
import UniformTypeIdentifiers
@testable import Circumflex

/// A canvas in a view that can undo, as it would be in a window.
@MainActor
final class CanvasSample: UIView {
    let canvas: LayoutCanvasView
    private let steps: UndoManager
    /// What the canvas has told whoever holds the page, in order.
    private(set) var pages: [PageLayout] = []
    private(set) var selections: [PageItem.ID?] = []

    override var undoManager: UndoManager? { steps }

    /// Everything done in a test happens in one event, so unless a test brings an undo manager of its own, that doesn't count.
    init(_ page: PageLayout, scale: CGFloat = 1, pixels: CGFloat = 2, undoManager: UndoManager? = nil) {
        canvas = LayoutCanvasView(page: page)
        steps = undoManager ?? UndoManager()
        super.init(frame: CGRect(origin: .zero, size: CGSize(width: page.size.width * scale, height: page.size.height * scale)))
        if undoManager == nil { steps.groupsByEvent = false }
        canvas.traitOverrides.displayScale = pixels
        canvas.frame = bounds
        addSubview(canvas)
        canvas.updateTraitsIfNeeded()
        canvas.onPageChange = { [weak self] in self?.pages.append($0) }
        canvas.onSelectionChange = { [weak self] in self?.selections.append($0) }
        canvas.layoutIfNeeded()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Every line of text on the page, as it is on screen.
    var lines: [LineLayer] {
        canvas.layoutIfNeeded()
        return canvas.lines
    }

    /// What's on screen, over white or whatever else is behind it.
    func screen(over paper: UIColor = .white) -> CGImage {
        canvas.layoutIfNeeded()
        let format = UIGraphicsImageRendererFormat()
        format.scale = canvas.traitCollection.displayScale
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: bounds.size, format: format).image { context in
            paper.setFill()
            context.fill(bounds)
            canvas.layer.render(in: context.cgContext)
        }.cgImage!
    }

    /// Every pixel of the screen as Core Animation draws it, now or some seconds into an animation: blue, green, red and alpha.
    ///
    /// It has things that `screen` leaves out, shadows among them. Bitmaps come out upside down, so it's only good for seeing
    /// whether anything has changed, or how much there is of something.
    func pixels(after seconds: TimeInterval = 0) -> [UInt8] {
        canvas.layoutIfNeeded()
        let width = Int(bounds.width), height = Int(bounds.height)
        let format = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: width, height: height,
                                                              mipmapped: false)
        format.usage = [.renderTarget, .shaderRead]
        format.storageMode = .shared
        let commands = MTLCreateSystemDefaultDevice()!.makeCommandQueue()!
        let texture = commands.device.makeTexture(descriptor: format)!
        let renderer = CARenderer(mtlTexture: texture, options: [kCARendererMetalCommandQueue: commands])
        renderer.layer = layer
        renderer.bounds = bounds
        CATransaction.flush()
        renderer.beginFrame(atTime: CACurrentMediaTime() + seconds, timeStamp: nil)
        renderer.addUpdate(bounds)
        renderer.render()
        renderer.endFrame()
        let last = commands.makeCommandBuffer()
        last?.commit()
        last?.waitUntilCompleted()
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        texture.getBytes(&pixels, bytesPerRow: width * 4, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        return pixels
    }

    /// Drags something from one place on the page to others, and lets go.
    func drag(_ from: CGPoint, to places: CGPoint...) {
        canvas.takeHold(at: [from.applying(canvas.pageTransform)])
        for place in places { canvas.move(to: [place.applying(canvas.pageTransform)]) }
        canvas.letGo()
    }

    func tap(_ place: CGPoint) { canvas.tap(at: place.applying(canvas.pageTransform)) }

    /// Presses a key, if the canvas takes any notice of it.
    @discardableResult
    func press(_ input: String, _ modifiers: UIKeyModifierFlags = []) -> Bool {
        guard let key = canvas.keyCommands?.first(where: { $0.input == input && $0.modifierFlags == modifiers }),
              let action = key.action else { return false }
        canvas.perform(action, with: key)
        return true
    }

    /// How many times undo has something to undo, undoing it all on the way.
    func undoEverything() -> Int {
        var count = 0
        while steps.canUndo { steps.undo(); count += 1 }
        return count
    }
}

extension LayoutCanvasView {
    /// The lines of text that there's something of, now.
    var lines: [LineLayer] {
        func lines(in layer: CALayer) -> [LineLayer] {
            (layer.sublayers ?? []).flatMap { sublayer in (sublayer as? LineLayer).map { [$0] } ?? lines(in: sublayer) }
        }
        return lines(in: pageView.layer)
    }

    /// What there is of a picture's image, now.
    func image(of id: PageItem.ID) -> UIImage? { (pageView[id]?.subviews.first as? UIImageView)?.image }
}

extension PageLayout {
    /// A page of 600 by 800: a headline, three columns linked to a frame below them, and a picture on the text.
    static func newspaper(words: Int = 700, picture: PageItem.Picture? = nil) -> PageLayout {
        let text = Sample.paragraphs(12).split(separator: " ", omittingEmptySubsequences: false).prefix(words)
            .joined(separator: " ")
        return PageLayout(size: CGSize(width: 600, height: 800), items: [
            .text(id: "headline", frame: CGRect(x: 40, y: 30, width: 520, height: 50)),
            .text(id: "story", frame: CGRect(x: 40, y: 90, width: 520, height: 440), columns: 3, gutter: 16),
            .text(id: "rest", frame: CGRect(x: 40, y: 560, width: 520, height: 200), columns: 2, gutter: 16),
            PageItem(id: "picture", frame: CGRect(x: 220, y: 220, width: 160, height: 120),
                     runaround: Runaround(.clippingPath, outset: 12), content: .picture(picture ?? PageItem.Picture(.scene))),
        ], stories: [
            PageStory(id: "head", text: Sample.text("Pictures Came Later", font: UIFont(name: "Georgia-Bold", size: 36)!),
                      frames: ["headline"]),
            PageStory(id: "body", text: Sample.text(text, font: UIFont(name: "Georgia", size: 11)!), frames: ["story", "rest"]),
        ])
    }
}

extension UIImage {
    /// A picture of a sun over a hill, 320 by 240, opaque.
    static let scene = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 240)).image { context in
        UIColor(red: 0.55, green: 0.8, blue: 0.95, alpha: 1).setFill()
        context.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
        UIColor(red: 1, green: 0.8, blue: 0.2, alpha: 1).setFill()
        context.cgContext.fillEllipse(in: CGRect(x: 200, y: 25, width: 70, height: 70))
        UIColor(red: 0.3, green: 0.6, blue: 0.3, alpha: 1).setFill()
        context.cgContext.fillEllipse(in: CGRect(x: -60, y: 130, width: 440, height: 300))
    }

    static func black(_ size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { context in
            UIColor.black.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }

    /// An image that comes from a file, turned in one of the eight ways that a camera can be held.
    static func file(_ image: CGImage, as type: UTType = .jpeg, turned: Int = 1) -> UIImage {
        let data = NSMutableData(), file = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(file, image, [kCGImagePropertyOrientation: turned] as CFDictionary)
        CGImageDestinationFinalize(file)
        return UIImage(data: data as Data)!
    }
}

extension CGImage {
    /// Red, green and blue as strong as they come, each from a corner of its own and running into the others.
    static func shades(_ space: CFString = CGColorSpace.displayP3, bits: Int = 8, width: Int = 800, height: Int = 600,
                       alpha: CGFloat? = nil) -> CGImage {
        let space = CGColorSpace(name: space)!, isGray = space.model == .monochrome
        let opaque: CGImageAlphaInfo = isGray ? .none : .noneSkipLast
        let info = (alpha == nil ? opaque : .premultipliedLast).rawValue
        let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: bits, bytesPerRow: 0, space: space,
                                bitmapInfo: info | (bits == 16 ? CGBitmapInfo.byteOrder16Little.rawValue : 0))!
        func run(_ colors: [CGFloat], to end: CGPoint) {
            let gradient = CGGradient(colorSpace: space, colorComponents: colors, locations: nil, count: 2)!
            context.drawLinearGradient(gradient, start: .zero, end: end, options: [])
        }
        context.setAlpha(alpha ?? 1)
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        run(isGray ? [1, 1, 0.4, 1] : [1, 0, 0, 1, 0, 1, 0, 1], to: CGPoint(x: width, y: 0))
        run(isGray ? [0, 0, 0, 1] : [0, 0, 1, 0, 0, 0, 1, 1], to: CGPoint(x: 0, y: height))
        context.endTransparencyLayer()
        return context.makeImage()!
    }
}

/// An image as rows of pixels, each from 0 for black or clear to 255 for white.
struct Pixels: CustomReflectable {
    let width: Int
    let height: Int
    private let bytes: [UInt8]

    init(_ image: CGImage) {
        width = image.width
        height = image.height
        var bytes = [UInt8](repeating: 255, count: width * height)
        let size = CGRect(x: 0, y: 0, width: width, height: height)
        bytes.withUnsafeMutableBytes {
            let context = CGContext(data: $0.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                    bytesPerRow: image.width, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)
            context?.setFillColor(gray: 1, alpha: 1)
            context?.fill(size)
            context?.draw(image, in: size)
        }
        self.bytes = bytes
    }

    /// What's printed when a test fails. Printing every pixel takes minutes.
    var customMirror: Mirror { Mirror(self, children: ["width": width, "height": height]) }

    subscript(x: Int, y: Int) -> UInt8 { x >= 0 && y >= 0 && x < width && y < height ? bytes[y * width + x] : 255 }

    /// Whether nobody could tell two images apart.
    func looksLike(_ other: Pixels) -> Bool {
        guard width == other.width, height == other.height else { return false }
        // Nearly always they're exactly alike, which is quick to tell. Going through them one by one takes ages.
        return Data(bytes) == Data(other.bytes) || !zip(bytes, other.bytes).contains { abs(Int($0) - Int($1)) > 4 }
    }

    /// How much of the ink in another image isn't here, and how much is here that isn't there. Lines are nudged on to whole
    /// pixels of the screen, so it may be a pixel off, but never more.
    ///
    /// Looking at some 80,000 of the pixels, evenly spread, is enough to tell.
    func compared(with expected: Pixels) -> (ink: Int, missing: Int, extra: Int) {
        var ink = 0, missing = 0, extra = 0
        for pixel in stride(from: 0, to: expected.width * expected.height, by: expected.width * expected.height / 80_000 | 1) {
            let (y, x) = pixel.quotientAndRemainder(dividingBy: expected.width)
            if expected[x, y] < 60 { ink += 1; if darkest(near: x, y) > 140 { missing += 1 } }
            if self[x, y] < 60, expected.darkest(near: x, y) > 140 { extra += 1 }
        }
        return (ink, missing, extra)
    }

    /// The darkest pixel within a pixel or so of one.
    func darkest(near x: Int, _ y: Int, within reach: Int = 1) -> UInt8 {
        var darkest: UInt8 = 255
        for dy in -reach...reach { for dx in -reach...reach { darkest = min(darkest, self[x + dx, y + dy]) } }
        return darkest
    }
}

/// An image as red, green and blue.
struct Colors {
    private let width: Int
    private let height: Int
    private let bytes: [UInt8]

    init(_ image: CGImage) {
        width = image.width
        height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        bytes.withUnsafeMutableBytes {
            let context = CGContext(data: $0.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                                    bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        self.bytes = bytes
    }

    subscript(x: Int, y: Int) -> (UInt8, UInt8, UInt8) {
        guard x >= 0, y >= 0, x < width, y < height else { return (0, 0, 0) }
        let start = (y * width + x) * 4
        return (bytes[start], bytes[start + 1], bytes[start + 2])
    }
}
