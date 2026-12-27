import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// A SwiftUI view in a window of its own, where it updates as it would in an app.
@MainActor
final class Stage {
    let window: UIWindow

    init(size: CGSize = CGSize(width: 600, height: 400), @ViewBuilder _ content: @escaping () -> some View) {
        window = UIWindow(frame: CGRect(origin: .zero, size: size))
        // What's looked for in a photograph is dark text, however the device is set.
        window.overrideUserInterfaceStyle = .light
        let controller = UIHostingController(rootView: Hosted(content: content))
        // A view keeps clear of what a device has at the edges of its screen, which isn't the same on any two of them.
        controller.safeAreaRegions = []
        window.rootViewController = controller
        window.isHidden = false
        window.layoutIfNeeded()
    }

    /// How text goes around something in the middle of a page that's 600 points wide and 400 high.
    static func flow(@ViewBuilder around thing: @escaping () -> some View) throws -> StoryFlow {
        var flow: StoryFlow?
        _ = Stage {
            TextFlow(Sample.text(Sample.paragraphs(12))) {
                ZStack {
                    TextFlowFrame()
                    thing()
                }
            }
            .onFlowChange { flow = $0 }
        }
        return try #require(flow)
    }

    /// Has SwiftUI act on what has changed. The run loop goes around first, as it does between one touch and the next, because
    /// iOS 18 does nothing until then.
    func update() async {
        await withCheckedContinuation { done in DispatchQueue.main.async { done.resume() } }
        window.layoutIfNeeded()
    }

    /// The first view of a kind in the window.
    func find<Kind: UIView>(_ kind: Kind.Type) -> Kind? {
        var views: [UIView] = [window]
        while let view = views.popLast() {
            if let found = view as? Kind { return found }
            views += view.subviews
        }
        return nil
    }

    /// What's on the screen, with a pixel to a point unless there should be more.
    func photograph(scale: CGFloat = 1) -> Photograph {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.preferredRange = .standard
        let renderer = UIGraphicsImageRenderer(size: window.bounds.size, format: format)
        return Photograph(renderer.image { window.layer.render(in: $0.cgContext) })
    }
}

/// Changes something to and fro in animations: three times, and more often if there hasn't been enough to see of it yet.
///
/// A machine that has a lot to do may not get to draw anything between the start of an animation and its end.
@MainActor
func animate(_ change: @escaping () -> Void, until isEnough: () -> Bool) async {
    for time in 0..<40 where time < 3 || !isEnough() {
        await withCheckedContinuation { done in
            withAnimation(.linear(duration: 0.4)) { change() } completion: { done.resume() }
        }
    }
}

/// Makes its content in a body, so that SwiftUI notices when a model it's made from changes.
private struct Hosted<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View { content() }
}

/// Where the corners of a view are, clockwise from its top left, on every frame of an animation as well.
struct Corners: PreferenceKey {
    static let all = Anchor<[CGPoint]>.Source([.topLeading, .topTrailing, .bottomTrailing, .bottomLeading])
    static let defaultValue: Anchor<[CGPoint]>? = nil
    static func reduce(value: inout Anchor<[CGPoint]>?, nextValue: () -> Anchor<[CGPoint]>?) { value = value ?? nextValue() }
}

extension View {
    /// Tells where the view inside this one is that has its corners as a preference.
    func onCorners(_ action: @escaping ([CGPoint]) -> Void) -> some View {
        overlayPreferenceValue(Corners.self) { anchor in
            GeometryReader { geometry in
                let corners = anchor.map { geometry[$0] } ?? []
                Color.clear.onChange(of: corners, initial: true) { action(corners) }
            }
        }
    }
}

/// A picture whose pixels can be looked at.
struct Photograph {
    let image: CGImage
    private let bytes: [UInt8]
    /// Where there's any red in each row of pixels, even if it's only the edge of something.
    let red: [[Range<Int>]]
    /// Where it's gray or darker in each row.
    let ink: [[Range<Int>]]

    init(_ picture: UIImage) {
        let image = picture.cgImage!, width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        bytes.withUnsafeMutableBytes {
            let context = CGContext(data: $0.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                    bytesPerRow: width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        func runs(where isWanted: (_ red: Int, _ green: Int) -> Bool) -> [[Range<Int>]] {
            bytes.withUnsafeBufferPointer { bytes in
                (0..<height).map { y in
                    var runs: [Range<Int>] = [], start: Int?
                    for x in 0...width {
                        let pixel = (y * width + x) * 4
                        let isIn = x < width && isWanted(Int(bytes[pixel]), Int(bytes[pixel + 1]))
                        if isIn, start == nil { start = x }
                        if !isIn, let first = start { runs.append(first..<x); start = nil }
                    }
                    return runs
                }
            }
        }
        self.image = image
        self.bytes = bytes
        red = runs { $0 - $1 > 24 }
        ink = runs { $0 < 200 && $1 < 200 }
    }

    /// The red, green and blue of a pixel, from 0 to 255.
    func color(x: Int, y: Int) -> [Int] { (0..<3).map { Int(bytes[(y * image.width + x) * 4 + $0]) } }

    /// How many dark pixels there are in part of the picture, or in all of it.
    func inkedPixels(in part: CGRect? = nil) -> Int {
        let part = part ?? CGRect(x: 0, y: 0, width: image.width, height: image.height), columns = Int(part.minX)..<Int(part.maxX)
        return ink[Int(part.minY)..<Int(part.maxY)].joined().reduce(0) { $0 + $1.clamped(to: columns).count }
    }

    /// The box around the ink, or the red, in each line of text: rows that have some, one after another, up to one that hasn't.
    func lines(of color: KeyPath<Photograph, [[Range<Int>]]>) -> [CGRect] {
        var lines: [CGRect] = []
        for (y, runs) in self[keyPath: color].enumerated() {
            guard let left = runs.first?.lowerBound, let right = runs.last?.upperBound else { continue }
            let row = CGRect(x: left, y: y, width: right - left, height: 1)
            if let line = lines.last, line.maxY == row.minY {
                lines[lines.count - 1] = line.union(row)
            } else {
                lines.append(row)
            }
        }
        return lines
    }
}
