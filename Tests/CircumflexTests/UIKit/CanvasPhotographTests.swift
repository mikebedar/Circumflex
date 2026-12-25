import Accelerate
import Testing
import UIKit
@testable import Circumflex

/// Images that have far more pixels than the screen shows of them.
///
/// There's only so much room to make smaller ones of them, and some of these tests keep all of it busy.
@MainActor @Suite("Photographs on a page", .serialized)
struct CanvasPhotographTests {
    /// A page with one photograph on it.
    private func page(_ image: UIImage, at frame: CGRect, size: CGSize = CGSize(width: 300, height: 400)) -> PageLayout {
        PageLayout(size: size, items: [.picture(id: "photograph", image: image, frame: frame, scaling: .stretch)])
    }

    // MARK: The same to look at

    /// Every part of every color a view shows, those that are wider or brighter than usual included.
    private func colors(of view: UIView) -> [Float] {
        view.layoutIfNeeded()
        let width = Int(view.bounds.width), height = Int(view.bounds.height)
        var colors = [Float](repeating: 0, count: width * height * 4)
        colors.withUnsafeMutableBytes {
            let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.floatComponents.rawValue
                | CGBitmapInfo.byteOrder32Little.rawValue
            let context = CGContext(data: $0.baseAddress, width: width, height: height, bitsPerComponent: 32,
                                    bytesPerRow: width * 16, space: CGColorSpace(name: CGColorSpace.extendedDisplayP3)!,
                                    bitmapInfo: info)!
            context.interpolationQuality = .high
            view.layer.render(in: context)
        }
        return colors
    }

    /// How far apart two views look, on average and where it's most.
    private func difference(_ a: UIView, _ b: UIView) -> (mean: Float, most: Float) {
        let looks = [a, b].map(colors)
        #expect(vDSP.maximum(looks[1]) > 0.3)
        let off = vDSP.absolute(vDSP.subtract(looks[0], looks[1]))
        return (vDSP.mean(off), vDSP.maximum(off))
    }

    @Test("In as many pixels as the screen has for it, an image looks as it does in all of its own", arguments: LargeImage.kinds,
          [CGSize(width: 266, height: 199), CGSize(width: 780, height: 580)])
    func looks(_ kind: LargeImage, size: CGSize) {
        let image = kind.image(), window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.traitOverrides.displayScale = 1
        window.tintColor = .orange
        window.isHidden = false
        defer { window.isHidden = true }
        let canvas = LayoutCanvasView(page: page(image, at: CGRect(origin: .zero, size: size), size: size))
        let plain = UIImageView(image: image)
        for view in [plain, canvas] {
            view.frame.size = size
            window.addSubview(view)
        }
        window.layoutIfNeeded()
        let found = difference(canvas, plain)
        #expect(found.mean < 0.004 && found.most < 0.06, "\(found)")
        // One pixel in three each way is enough at the first size. The second takes all of them, but a file has to be unpacked
        // all the same.
        let shown = canvas.image(of: "photograph"), across = (shown?.size.width ?? 0) * (shown?.scale ?? 0)
        #expect((shown === image) != kind.isDrawnAgain && (shown?.cgImage === image.cgImage) != kind.isDrawnAgain)
        #expect(across >= min(size.width, image.size.width * image.scale))
        // Core Animation can show these colors as they are, and has nothing to convert on the main thread.
        guard kind.isDrawnAgain, let drawn = shown?.cgImage, let bitmap = image.cgImage else { return }
        #expect([CGColorSpace.sRGB, CGColorSpace.extendedSRGB].contains(drawn.colorSpace?.name))
        #expect(drawn.bitsPerComponent >= bitmap.bitsPerComponent)
    }

    @Test("Detail that's too fine to be seen turns into an even gray, and not into a pattern")
    func fine() {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let four = UIGraphicsImageRenderer(size: CGSize(width: 2, height: 2), format: format).image { context in
            for at in 0...1 { context.fill(CGRect(x: at, y: at, width: 1, height: 1)) }
        }
        let checks = UIGraphicsImageRenderer(size: CGSize(width: 1000, height: 1000), format: format).image { context in
            UIColor(patternImage: four).setFill()
            context.fill(context.format.bounds)
        }
        let small = CGSize(width: 180, height: 180)
        let page = page(.file(checks.cgImage!, as: .png), at: CGRect(origin: .zero, size: small), size: small)
        let shown = Pixels(CanvasSample(page, pixels: 1).screen())
        for y in stride(from: 5, to: 175, by: 7) { for x in 5..<175 { #expect(abs(Int(shown[x, y]) - 128) < 12) } }
    }

    @Test("An image that looks different in the dark is shown as it should be there, from the start and after a change",
          arguments: [true, false])
    func dark(isTinted: Bool) {
        let looks = UIImageAsset(), light = UIImage.file(.shades(CGColorSpace.sRGB))
        looks.register(light, with: UITraitCollection(userInterfaceStyle: .light))
        looks.register(.file(.shades(CGColorSpace.sRGB, alpha: 0.3), as: .png),
                       with: UITraitCollection(userInterfaceStyle: .dark))
        let stencil = UIImage.file(.shades(CGColorSpace.genericGrayGamma2_2, alpha: 0.5), as: .png)
        let image = isTinted ? stencil.withTintColor(.label) : light
        let size = CGSize(width: 200, height: 150), frame = CGRect(origin: .zero, size: size)
        for styles in [[UIUserInterfaceStyle.light, .dark, .light], [.dark, .light]] {
            let window = UIWindow(frame: frame), plain = UIImageView(image: image)
            let canvas = LayoutCanvasView(page: page(image, at: frame, size: size))
            window.traitOverrides.displayScale = 2
            window.isHidden = false
            defer { window.isHidden = true }
            window.overrideUserInterfaceStyle = styles[0]
            plain.frame = frame
            window.addSubview(plain)
            window.addSubview(canvas)
            var before: [Float] = []
            for style in styles {
                window.overrideUserInterfaceStyle = style
                window.layoutIfNeeded()
                let found = difference(canvas, plain)
                #expect(found.most < 0.06, "\(styles.map(\.rawValue)), \(style.rawValue): \(found)")
                #expect(isTinted || canvas.image(of: "photograph")?.cgImage?.width == 400)
                #expect(colors(of: plain) != before)
                before = colors(of: plain)
            }
        }
    }

    @Test("Of an image that has a variant for each kind of screen, there are as many pixels as this one needs",
          arguments: [1, 2, 3] as [CGFloat])
    func variants(held: CGFloat) {
        let variants = UIImageAsset()
        for scale in [1, 2, 3] {
            let file = UIImage.file(.shades(CGColorSpace.sRGB, width: 500 * scale, height: 375 * scale))
            variants.register(UIImage(cgImage: file.cgImage!, scale: CGFloat(scale), orientation: .up),
                              with: UITraitCollection(displayScale: CGFloat(scale)))
        }
        // It covers 560 pixels, and the variant for a screen like this one has 1000.
        let image = variants.image(with: UITraitCollection(displayScale: held))
        let sample = ScrollSample(page(image, at: CGRect(x: 0, y: 0, width: 280, height: 210)))
        let contents = sample.canvas.pageView["photograph"]?.subviews.first?.layer.contents
        #expect(contents.map { ($0 as! CGImage).width } == 1000)
    }

    @Test("Smart Invert leaves photographs as they are, and inverts what the paper shows through along with the page")
    func inverted() {
        let drawing = UIImage.file(.shades(alpha: 0.4), as: .png)
        let images = [UIImage.file(.shades()), .file(.shades(CGColorSpace.genericGrayGamma2_2)), drawing]
        let items = images.enumerated().map { index, image in
            PageItem.picture(id: "\(index)", image: image, frame: CGRect(x: 20, y: 130 * index + 10, width: 160, height: 120))
        }
        let sample = CanvasSample(PageLayout(size: CGSize(width: 200, height: 400), items: items))
        /// The pictures that are left as they are. It's enough if a view that they're in says so.
        func kept() -> [Int] {
            sample.canvas.layoutIfNeeded()
            return images.indices.filter { index in
                sequence(first: sample.canvas.pageView["\(index)"]!.subviews[0], next: \.superview)
                    .contains(where: \.accessibilityIgnoresInvertColors)
            }
        }
        #expect(kept() == [0, 1])
        sample.canvas.page["0"]?.content = .picture(PageItem.Picture(drawing))
        sample.canvas.page["2"]?.content = .picture(PageItem.Picture(images[0]))
        #expect(kept() == [1, 2])
    }

    // MARK: No more pixels than there's use for

    @Test("An image has a pixel for each that it covers on the screen, and never as many as two each way", arguments: 0..<4)
    func pixels(_ seed: Int) async throws {
        var random = TouchSample(seed)
        let sample = ScrollSample(page(.file(.shades(width: 3200, height: 2400)), at: .zero)), canvas = sample.canvas
        for _ in 0..<8 {
            let width = random.number(20...280), zoom = random.number(0.2...6), needed = width * zoom * 2
            canvas.page["photograph"]?.frame = CGRect(x: 10, y: 10, width: width, height: width * 0.75)
            sample.scroll.setZoomScale(zoom, animated: false)
            sample.show()
            /// How many pixels across the image has that's shown.
            var across: CGFloat { CGFloat(canvas.image(of: "photograph")?.cgImage?.width ?? 0) }
            func isRight() -> Bool { needed > 1600 ? across == 3200 : across >= needed && across <= needed * 2 }
            await sample.wait(until: isRight)
            try #require(isRight(), "seed \(seed): \(across) for \(needed)")
        }
    }

    @Test("Thirty photographs that are all in sight are all there at once, and take no more memory than the screen has room for")
    func thirty() async {
        let file = UIImage.file(.shades(CGColorSpace.sRGB, width: 1200, height: 900))
        let sample = ScrollSample(PageLayout(size: CGSize(width: 1200, height: 1600), items: (0..<30).map { index in
            .picture(id: "\(index)", image: UIImage(cgImage: file.cgImage!),
                     frame: CGRect(x: index % 5 * 240, y: index / 5 * 266, width: 228, height: 171))
        }))
        /// What there is of each that's there, in bytes.
        func held() -> [Int] {
            (0..<30).compactMap { sample.canvas.image(of: "\($0)")?.cgImage }.map { $0.bytesPerRow * $0.height }
        }
        #expect(held().count < 30)
        sample.scroll.setZoomScale(0.25, animated: false)
        sample.show()
        #expect(held().count == 30)
        // Each covers 57 by 43 points of the screen, which has two pixels to a point, and a pixel takes four bytes.
        let covered = 30 * 114 * 86 * 4
        await sample.wait { held().reduce(0, +) < 2 * covered }
        #expect(held().count == 30 && held().reduce(0, +) < 2 * covered)
    }

    @Test("A photograph that an app looks up by its name is made smaller too, even with the very traits that the canvas has")
    func named() throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try UIImage(cgImage: .shades()).jpegData(compressionQuality: 1)!.write(to: folder.appending(path: "photograph.jpg"))
        let sample = CanvasSample(PageLayout(size: CGSize(width: 300, height: 400)))
        let traits = sample.canvas.traitCollection
        let photograph = try #require(UIImage(named: "photograph.jpg", in: Bundle(url: folder), compatibleWith: traits))
        sample.canvas.page = page(photograph, at: CGRect(x: 0, y: 0, width: 200, height: 150))
        sample.canvas.layoutIfNeeded()
        #expect(sample.canvas.image(of: "photograph")?.size == CGSize(width: 400, height: 300))
    }

    // MARK: Ahead of time

    /// Photographs one below another.
    private func column(_ watches: [Watch], every distance: Int) -> ScrollSample {
        let size = CGSize(width: 300, height: distance * watches.count)
        return ScrollSample(PageLayout(size: size, items: watches.enumerated().map { index, watch in
            .picture(id: "\(index)", image: watch.image(),
                     frame: CGRect(x: 20, y: distance * index + 20, width: 240, height: 180))
        }))
    }

    @Test("What can't be seen yet is made ready on another thread, and what can be seen is always there")
    func threads() async {
        let watches = (0..<8).map { _ in Watch() }, sample = column(watches, every: 400)
        func isThere(_ index: Int) -> Bool { sample.canvas.image(of: "\(index)") != nil }
        #expect(isThere(0) && !isThere(7))
        for offset in stride(from: CGFloat(0), through: 2800, by: 40) {
            sample.scroll.contentOffset.y = offset
            sample.show()
            let next = Int(offset + 400) / 400
            for index in 0..<8 where offset < CGFloat(400 * index + 200) && offset > CGFloat(400 * index - 380) {
                #expect(isThere(index), "\(index) at \(offset)")
            }
            // The next one comes into sight in no more than ten steps, which is a tenth of a second or so. That's enough on any
            // machine that isn't as busy as one that's running tests.
            if next < 8 { await sample.wait { isThere(next) } }
        }
        #expect(watches.dropFirst().allSatisfy { $0.wasRead && !$0.wasReadOnMain } && !isThere(0))
        // Somewhere else all of a sudden.
        sample.scroll.contentOffset.y = 0
        sample.show()
        #expect(isThere(0) && !isThere(7))
    }

    @Test("A photograph that comes into sight before its turn came is there all the same, however slowly it's scrolled to")
    func early() async {
        let others = [Watch(), Watch()], frame = CGRect(x: 20, y: 500, width: 160, height: 120)
        for watch in others { watch.close() }
        // The others are further down, but they come first, so this one has to wait until they're made.
        let sample = ScrollSample(PageLayout(size: CGSize(width: 300, height: 2000), items: [
            .picture(id: "0", image: others[0].image(), frame: frame.offsetBy(dx: 0, dy: 400)),
            .picture(id: "1", image: others[1].image(), frame: frame.offsetBy(dx: 0, dy: 550)),
            .picture(id: "early", image: Watch().image(), frame: frame),
        ]))
        await sample.wait { others.allSatisfy(\.wasRead) }
        for offset in stride(from: CGFloat(0), through: 120, by: 4) {
            sample.scroll.contentOffset.y = offset
            sample.show()
            #expect((sample.canvas.image(of: "early") != nil) == (offset > 100), "\(offset)")
        }
        for watch in others { watch.open() }
    }

    @Test("What's been scrolled past before its turn came is never made")
    func passed() async {
        let watches = (0..<16).map { _ in Watch() }
        func isThere(_ index: Int) -> Bool { sample.canvas.image(of: "\(index)") != nil }
        // There are never more than two in the making, so these are in the way of all the others.
        watches[2].close()
        watches[3].close()
        let sample = column(watches, every: 200)
        await sample.wait { watches[2].wasRead && watches[3].wasRead }
        sample.scroll.contentOffset.y = 2800
        sample.show()
        #expect(isThere(15) && !isThere(12))
        // What's just been on the screen could still be sliding away, so it isn't let go of at once.
        await sample.wait { !isThere(0) }
        watches[2].open()
        watches[3].open()
        await sample.wait { isThere(12) }
        #expect(isThere(12) && !watches[4..<8].contains { $0.wasRead })
        // They'd have been next, though.
        sample.scroll.contentOffset.y = 0
        sample.show()
        await sample.wait { isThere(4) }
        #expect(isThere(4))
    }

    @Test("Zooming in, a photograph stays as it is until fingers are done and it's been made sharper, and nobody waits for that")
    func sharper() async {
        let watch = Watch(), scroll = Pinched()
        let sample = ScrollSample(page(watch.image(), at: CGRect(x: 0, y: 0, width: 150, height: 112)), in: scroll)
        let before = sample.canvas.image(of: "photograph")
        #expect(before?.cgImage?.width == 400)
        watch.close()
        scroll.isPinched = true
        for zoom in [2, 4, 2] as [CGFloat] {
            scroll.setZoomScale(zoom, animated: false)
            sample.show()
            #expect(sample.canvas.image(of: "photograph") === before && !watch.wasRead)
        }
        scroll.isPinched = false
        await sample.wait { watch.wasRead }
        #expect(sample.canvas.image(of: "photograph") === before && watch.wasRead)
        watch.open()
        await sample.wait { sample.canvas.image(of: "photograph") !== before }
        #expect(sample.canvas.image(of: "photograph")?.cgImage?.width == 800 && !watch.wasReadOnMain)
    }

    @Test("A photograph that's been swapped for another while it was being made doesn't turn up afterwards")
    func swapped() async {
        // Small ones don't have to be made at all.
        let watch = Watch(), other = UIImage.file(.shades(width: 400, height: 300))
        watch.close()
        // It's out of sight, but near enough to be made.
        let sample = ScrollSample(page(watch.image(), at: CGRect(x: 0, y: 500, width: 150, height: 112),
                                       size: CGSize(width: 300, height: 1200)))
        #expect(sample.canvas.image(of: "photograph") == nil)
        await sample.wait { watch.wasRead }
        sample.canvas.page["photograph"]?.content = .picture(PageItem.Picture(other))
        sample.show()
        #expect(sample.canvas.image(of: "photograph") === other)
        watch.open()
        await sample.wait { watch.isGone }
        #expect(watch.isGone && sample.canvas.image(of: "photograph") === other)
    }
}

/// An image that a page can have on it.
struct LargeImage: CustomTestStringConvertible, Sendable {
    let testDescription: String
    /// Whether it's drawn again before it's shown. There's no need to if an app has drawn it itself, and anything that would look
    /// different afterwards has to be left alone.
    var isDrawnAgain = true
    let image: @Sendable () -> UIImage

    /// All of 800 by 600 pixels or so.
    static let kinds: [LargeImage] = (1...8).map { turned in
        LargeImage(testDescription: "a photograph, turned \(turned)") { .file(.shades(), turned: turned) }
    } + [
        LargeImage(testDescription: "HEIC") { .file(.shades(), as: .heic) },
        LargeImage(testDescription: "PNG") { .file(.shades(CGColorSpace.sRGB), as: .png) },
        LargeImage(testDescription: "16 bits") { .file(.shades(bits: 16), as: .png) },
        LargeImage(testDescription: "16 bits, sRGB") { .file(.shades(CGColorSpace.sRGB, bits: 16), as: .png) },
        LargeImage(testDescription: "Adobe RGB") { .file(.shades(CGColorSpace.adobeRGB1998)) },
        LargeImage(testDescription: "the colors of television") { .file(.shades(CGColorSpace.itur_709)) },
        LargeImage(testDescription: "gray") { .file(.shades(CGColorSpace.genericGrayGamma2_2)) },
        LargeImage(testDescription: "an odd number of pixels") { .file(.shades(width: 803, height: 597)) },
        LargeImage(testDescription: "three pixels to a point") {
            UIImage(cgImage: UIImage.file(.shades()).cgImage!, scale: 3, orientation: .right)
        },
        LargeImage(testDescription: "see-through") { .file(.shades(alpha: 0.4), as: .png) },
        LargeImage(testDescription: "gray and see-through") {
            .file(.shades(CGColorSpace.genericGrayGamma2_2, alpha: 0.4), as: .png)
        },
        LargeImage(testDescription: "a stencil") {
            .file(.shades(CGColorSpace.genericGrayGamma2_2, alpha: 0.4), as: .png).withRenderingMode(.alwaysTemplate)
        },
        LargeImage(testDescription: "one of an asset") {
            let asset = UIImageAsset(), screen = UITraitCollection(displayScale: 2)
            asset.register(UIImage(cgImage: UIImage.file(.shades()).cgImage!, scale: 2, orientation: .up), with: screen)
            return asset.image(with: screen)
        },
        LargeImage(testDescription: "drawn by the app", isDrawnAgain: false) { UIImage(cgImage: .shades()) },
        LargeImage(testDescription: "tinted", isDrawnAgain: false) {
            .file(.shades(CGColorSpace.genericGrayGamma2_2, alpha: 0.4), as: .png).withTintColor(.green)
        },
        LargeImage(testDescription: "stretched in the middle", isDrawnAgain: false) {
            let caps = UIEdgeInsets(top: 30, left: 40, bottom: 20, right: 10)
            return .file(.shades()).resizableImage(withCapInsets: caps, resizingMode: .stretch)
        },
        LargeImage(testDescription: "tiles", isDrawnAgain: false) {
            .file(.shades()).resizableImage(withCapInsets: .zero, resizingMode: .tile)
        },
        LargeImage(testDescription: "moving", isDrawnAgain: false) {
            .animatedImage(with: [.file(.shades()), .file(.shades(alpha: 0.4), as: .png)], duration: 1)!
        },
        LargeImage(testDescription: "from Core Image", isDrawnAgain: false) { UIImage(ciImage: CIImage(cgImage: .shades())) },
        LargeImage(testDescription: "a symbol", isDrawnAgain: false) {
            UIImage(systemName: "star.fill", withConfiguration: UIImage.SymbolConfiguration(pointSize: 500))!
        },
        LargeImage(testDescription: "turned around for reading from right to left", isDrawnAgain: false) {
            .file(.shades()).imageFlippedForRightToLeftLayoutDirection()
        },
        LargeImage(testDescription: "brighter than white", isDrawnAgain: false) {
            .file(.shades(CGColorSpace.itur_2100_PQ, bits: 16), as: .png)
        },
    ]
}

/// A photograph of 1600 by 1200 pixels that notices who draws it, and can keep them waiting.
private final class Watch: @unchecked Sendable {
    private let state = NSCondition()
    private var readers: [Bool] = [], isClosed = false, hasGone = false

    var wasRead: Bool { state.withLock { !readers.isEmpty } }
    var wasReadOnMain: Bool { state.withLock { readers.contains(true) } }
    /// Whether nobody has the image any more.
    var isGone: Bool { state.withLock { hasGone } }

    /// Has everyone wait who wants to draw it from now on, and forgets who has.
    func close() { state.withLock { (isClosed, readers) = (true, []) } }

    func open() {
        state.withLock { isClosed = false }
        state.broadcast()
    }

    func image() -> UIImage {
        var calls = CGDataProviderDirectCallbacks(version: 0, getBytePointer: { info in
            Unmanaged<Watch>.fromOpaque(info!).takeUnretainedValue().read()
        }, releaseBytePointer: nil, getBytesAtPosition: nil, releaseInfo: { info in
            let watch = Unmanaged<Watch>.fromOpaque(info!).takeRetainedValue()
            watch.state.withLock { watch.hasGone = true }
        })
        // A file is only read once, long before it's drawn. A mask over it is read each time, and this one hides nothing.
        let provider = CGDataProvider(directInfo: Unmanaged.passRetained(self).toOpaque(), size: 1600 * 1200, callbacks: &calls)!
        let mask = CGImage(maskWidth: 1600, height: 1200, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: 1600,
                           provider: provider, decode: nil, shouldInterpolate: true)!
        return UIImage(cgImage: Self.file.cgImage!.masking(mask)!)
    }

    private static let file = UIImage.file(.shades(width: 1600, height: 1200))
    private nonisolated(unsafe) static let mask = UnsafeRawPointer(calloc(1600 * 1200, 1)!)

    private func read() -> UnsafeRawPointer {
        state.withLock {
            readers.append(Thread.isMainThread)
            // If the one who's waiting is the one who would open it, that's a fault, but the test has to come to an end.
            let end = Date.now + 30
            while isClosed, state.wait(until: end) {}
            return Self.mask
        }
    }
}
