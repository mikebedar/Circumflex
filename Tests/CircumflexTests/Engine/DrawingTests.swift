import PDFKit
import Testing
import UIKit
@testable import Circumflex

@Suite("Drawing the text")
struct DrawingTests {
    private let page = PageLayout(size: CGSize(width: 300, height: 200),
                                  items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 300, height: 200))],
                                  stories: [PageStory(id: "s", text: Sample.text(Sample.paragraphs(2)), frames: ["a"])])

    private func drawing(of flow: PageFlow) throws -> Data {
        let frame = try #require(flow[frame: "a"])
        return try #require(UIGraphicsImageRenderer(size: page.size).image { frame.draw(in: $0.cgContext) }.pngData())
    }

    /// An app draws text long after it was set. TextKit's lines draw nothing once what they belong to has gone, and until the
    /// pool is emptied nothing has.
    @Test("Text draws just the same after everything used to set it has gone")
    func later() throws {
        let composer = PageComposer()
        let (flow, atOnce) = try autoreleasepool {
            let flow = composer.compose(page)
            return (flow, try drawing(of: flow))
        }
        let empty = PageLayout(size: page.size, items: page.items,
                               stories: [PageStory(id: "s", text: NSAttributedString(), frames: ["a"])])
        let blank = try drawing(of: PageComposer().compose(empty))
        #expect(atOnce != blank)
        #expect(try drawing(of: flow) == atOnce)
    }

    /// A red picture, half as wide as the page, cut to a ring. It lies on text that runs beside it.
    private func printed(_ outline: UnitPath?) -> PageLayout {
        let red = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image {
            UIColor.red.setFill()
            $0.fill(CGRect(x: 0, y: 0, width: 20, height: 20))
        }
        var page = page
        page.items.append(.picture(id: "p", image: red,
                                   frame: CGRect(x: 150, y: 20, width: 150, height: 150),
                                   clippingPath: outline.map { .path($0) }))
        return page
    }

    private static let ring: UnitPath = {
        let path = CGMutablePath(), center = CGPoint(x: 0.5, y: 0.5)
        path.addArc(center: center, radius: 0.5, startAngle: 0, endAngle: 2 * .pi, clockwise: false)
        path.closeSubpath()
        path.addArc(center: center, radius: 0.25, startAngle: 0, endAngle: -2 * .pi, clockwise: true)
        return UnitPath(path, in: CGRect(x: 0, y: 0, width: 1, height: 1))
    }()

    @Test("A page is drawn with its pictures cut to their clipping paths", arguments: [
        (ring, true, false, false), (nil, true, true, true), (UnitPath(), false, false, false),
    ])
    func pictures(outline: UnitPath?, onRing: Bool, inHole: Bool, inCorner: Bool) throws {
        let page = printed(outline), format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: page.size, format: format).image { PageComposer().draw(page, in: $0.cgContext) }
        let pixels = try #require(image.cgImage?.cropping(to: CGRect(x: 150, y: 20, width: 150, height: 150)))
        func isRed(_ x: Int, _ y: Int) throws -> Bool {
            let spot = try #require(pixels.cropping(to: CGRect(x: x, y: y, width: 1, height: 1)))
            let context = try #require(CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                                 space: CGColorSpaceCreateDeviceRGB(),
                                                 bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(spot, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            let pixel = try #require(context.data).assumingMemoryBound(to: UInt8.self)
            return pixel[0] > 200 && pixel[1] < 100 && pixel[3] > 200
        }
        #expect(try isRed(20, 75) == onRing)
        #expect(try isRed(75, 75) == inHole)
        #expect(try isRed(4, 4) == inCorner)
    }

    @Test("A page is printed in the colors for light, whatever the screen is like", arguments: [UIUserInterfaceStyle.light, .dark])
    func inTheDark(style: UIUserInterfaceStyle) {
        func onPaper(_ color: UIColor) -> Data? {
            var page = page
            let words = page.stories[0].text.string
            page.stories[0].text = NSAttributedString(string: words, attributes: [.font: Sample.georgia, .foregroundColor: color])
            return UIGraphicsImageRenderer(size: page.size).image {
                UIColor.white.setFill()
                $0.fill(CGRect(origin: .zero, size: page.size))
                PageComposer().draw(page, in: $0.cgContext)
            }.pngData()
        }
        UITraitCollection.current.modifyingTraits { $0.userInterfaceStyle = style }.performAsCurrent {
            let printed = onPaper(.label)
            #expect(printed != nil && printed == onPaper(.black) && printed != onPaper(.white))
        }
    }

    /// Sheets one under another, each with a frame that's linked to the next, and a picture that's half on one and half on
    /// another.
    private static func document(sheets: Int, of size: CGSize) -> PageLayout {
        let frames = (0..<sheets).map { "sheet \($0)" }, height = size.height * CGFloat(sheets)
        var page = PageLayout(size: CGSize(width: size.width, height: height), items: frames.enumerated().map { number, id in
            .text(id: id,
                  frame: CGRect(x: 20, y: 20 + size.height * CGFloat(number), width: size.width - 40, height: size.height - 40))
        })
        let red = UIGraphicsImageRenderer(size: CGSize(width: 9, height: 9)).image { UIColor.red.setFill(); $0.fill($0.format.bounds) }
        page.items.append(.picture(id: "p", image: red,
                                   frame: CGRect(x: 90, y: size.height - 50, width: 70, height: 100), scaling: .stretch))
        page.stories = [PageStory(id: "s", text: Sample.text(Sample.paragraphs(sheets * 3)), frames: frames)]
        return page
    }

    private static func pdf(of page: PageLayout, sheet: CGSize) -> Data {
        let composer = PageComposer()
        return UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: sheet)).pdfData {
            for top in stride(from: 0, to: page.size.height, by: sheet.height) {
                $0.beginPage()
                $0.cgContext.translateBy(x: 0, y: -top)
                composer.draw(page, in: $0.cgContext)
            }
        }
    }

    @Test("A document of several sheets can be printed one at a time, and each has just what's on it")
    func sheets() throws {
        let sheet = CGSize(width: 260, height: 300), page = Self.document(sheets: 4, of: sheet)
        let composer = PageComposer(), flow = composer.compose(page)
        let printed = try #require(PDFDocument(data: Self.pdf(of: page, sheet: sheet)))
        // Left to itself, a renderer makes a gray image if there's nothing in color on it.
        let format = UIGraphicsImageRendererFormat()
        format.preferredRange = .standard
        func image(of number: Int, _ draw: (CGContext) -> Void) -> Data? {
            UIGraphicsImageRenderer(size: sheet, format: format).image {
                $0.cgContext.translateBy(x: 0, y: -sheet.height * CGFloat(number))
                draw($0.cgContext)
            }.pngData()
        }
        for number in 0..<4 {
            let drawn = image(of: number) { composer.draw(page, in: $0) }
            let everything = image(of: number) { context in
                for item in page.items {
                    context.saveGState()
                    context.translateBy(x: item.frame.minX, y: item.frame.minY)
                    flow[frame: item.id]?.draw(in: context)
                    context.clip(to: item.box)
                    item.picture?.image.draw(in: item.box)
                    context.restoreGState()
                }
            }
            #expect(drawn == everything, "sheet \(number)")
            let words = { (text: String?) in text?.split(whereSeparator: \.isWhitespace).sorted() }
            #expect(words(printed.page(at: number)?.string) == words(flow[frame: "sheet \(number)"]?.text), "sheet \(number)")
        }
    }

    /// It would if every sheet had the whole document in it, most of it out of sight.
    @Test("Printing twice as many sheets doesn't make a PDF four times as large")
    func manySheets() {
        let sheet = CGSize(width: 260, height: 300)
        let sizes = [8, 16, 32].map { Self.pdf(of: Self.document(sheets: $0, of: sheet), sheet: sheet).count }
        #expect(sizes[2] - sizes[1] < (sizes[1] - sizes[0]) * 5 / 2, "\(sizes)")
    }

    @Test("In a PDF, text stays text")
    func pdf() throws {
        let page = printed(Self.ring), composer = PageComposer()
        let data = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: page.size)).pdfData {
            $0.beginPage()
            composer.draw(page, in: $0.cgContext)
        }
        // PDFKit has its own idea of what order lines beside a picture come in.
        let words = { (text: String) in text.split(whereSeparator: \.isWhitespace).sorted() }
        let found = try #require(PDFDocument(data: data)?.string), set = try #require(composer.compose(page)[frame: "a"]).text
        #expect(words(found) == words(set))
    }
}
