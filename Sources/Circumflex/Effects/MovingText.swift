import SwiftUI

/// The text of a frame on the canvas, if it changes little by little.
///
/// Its lines are shown as they are in any other frame, except for those that aren't where they belong yet, or have something on
/// them that isn't. What's on these has layers of its own, which are drawn once and then only moved.
@MainActor final class MovingText {
    /// Called when everything is where it belongs, so that all the lines can be shown as they are.
    var onEnd: (() -> Void)?
    private let finder = WordFinder()
    /// How the words in each column get to where they are now, or `nil` if there hasn't been anything to see of them.
    private var motions: [WordMotion]?
    private var pieces: [ShownPiece] = []
    /// When what's on the screen now is from.
    private var time = -TimeInterval.infinity
    private lazy var clock = FrameClock { [weak self] in self?.go(on: $0) }

    /// When everything is where it belongs.
    private var end: TimeInterval { motions?.map(\.end).max() ?? 0 }

    /// Takes note of where the text is now.
    ///
    /// - Parameters:
    ///   - columns: The lines of each column.
    ///   - time: What time it is.
    /// - Returns: The lines that are shown as they are.
    func follow(_ columns: [[LineFlow]], of text: NSAttributedString, at time: TimeInterval,
                _ style: WordMotion.Style) -> [LineFlow] {
        self.time = max(time, self.time)
        let before = motions
        let motions = (0..<max(columns.count, before?.count ?? 0)).map { index in
            let lines = index < columns.count ? columns[index].filter(\.canBeShown) : []
            guard let before else { return WordMotion(lines, of: text, style) }
            // What's in a column that wasn't there is new.
            let motion = index < before.count ? before[index] : WordMotion([], of: text, style)
            return motion.shows(lines, of: text, style) ? motion : motion.changed(to: lines, of: text, at: self.time, style, finder)
        }
        self.motions = motions
        finder.forgetUnused()
        return motions.flatMap { $0.still(at: self.time) }
    }

    /// Shows what's on its way.
    ///
    /// - Parameters:
    ///   - near: The parts of the frame that are near the screen.
    ///   - isWaiting: Whether it stays as it is until it's told to go on.
    func show(near: [CGRect], fit: PageFit, traits: UITraitCollection, in frame: CALayer, isWaiting: Bool) {
        var known = Dictionary(grouping: pieces, by: \.key)
        pieces = (motions ?? []).filter { time < $0.end }.flatMap { motion in
            motion.pieces.filter { piece in near.contains { $0.intersects(piece.bounds) } }.map {
                ShownPiece($0, of: motion, among: &known, fit: fit, traits: traits, in: frame)
            }
        }
        known.values.joined().forEach { $0.layer.removeFromSuperlayer() }
        pieces.forEach { $0.move(to: time) }
        clock.isRunning = !isWaiting && time < end
    }

    private func go(on time: TimeInterval) {
        self.time = max(time, self.time)
        pieces.forEach { $0.move(to: self.time) }
        guard self.time >= end else { return }
        clock.isRunning = false
        onEnd?()
    }

    /// Draws it again in the colors it has now.
    func draw(with traits: UITraitCollection) { pieces.forEach { $0.layer.draw(with: traits) } }

    /// Forgets where everything was. What there is next has always been there.
    func forget() {
        pieces.forEach { $0.layer.removeFromSuperlayer() }
        (pieces, motions, time) = ([], nil, -.infinity)
        clock.isRunning = false
    }
}

/// Something that's on its way, on the screen.
@MainActor private struct ShownPiece {
    let layer: LineLayer
    private let piece: WordMotion.Piece
    private let motion: WordMotion
    private let look: Look

    /// What a layer can be found by again after another change: where its line starts in the story, and how far along that it is.
    struct Key: Hashable {
        private let line: Int, start: Int

        init(_ piece: WordMotion.Piece) {
            line = piece.line.range.location
            start = Int(((piece.parts.first?.minX ?? 0) - piece.line.rect.minX).rounded())
        }
    }
    var key: Key { Key(piece) }

    /// - Parameter known: What there is already. What still looks the same is taken from there, and isn't drawn again.
    init(_ piece: WordMotion.Piece, of motion: WordMotion, among known: inout [Key: [ShownPiece]], fit: PageFit,
         traits: UITraitCollection, in frame: CALayer) {
        (self.piece, self.motion) = (piece, motion)
        let key = Key(piece), look = Look(of: piece, density: fit.density)
        let old = known[key]?.firstIndex { old in
            // While the canvas is being magnified, everything stays as sharp as it is.
            let look = fit.isChanging ? Look(of: piece, density: old.look.density) : look
            return old.look.isSame(as: look) && old.piece.line.looksLike(piece.line)
        }
        if let old = old.flatMap({ known[key]?.remove(at: $0) }) {
            layer = old.layer
            self.look = Look(of: piece, density: old.look.density)
        } else {
            layer = LineLayer()
            self.look = look
            layer.show(piece.line, piece.parts, from: look.origin, size: look.size, density: look.density, traits: traits)
            frame.addSublayer(layer)
        }
    }

    func move(to time: TimeInterval) {
        let now = motion.look(of: piece, at: time)
        layer.position = look.corner.applying(now.transform)
        layer.setAffineTransform(CGAffineTransform(scaleX: now.transform.a, y: now.transform.d))
        layer.opacity = Float(now.opacity)
    }
}

/// How a piece is drawn in its layer, and where that belongs.
private struct Look {
    /// Where the corner of the layer is in the frame, once the piece is where it belongs.
    let corner: CGPoint
    let size: CGSize
    /// Where the line starts in the layer, on its baseline.
    let origin: CGPoint
    let density: CGFloat
    /// Where the parts of the line are that are drawn, from where it starts.
    private let parts: [Span]

    /// The most pixels that a layer has on a side. It only takes that many if the canvas is magnified a lot, and then it's a little
    /// soft until it's where it belongs.
    private static let most: CGFloat = 4096

    init(of piece: WordMotion.Piece, density: CGFloat) {
        let line = piece.line, reach = line.reach, box = piece.box
        let density = min(density, Self.most / max(1, box.width, box.height))
        // It's on the same pixels as the whole line will be, so there's nothing to see of it when that takes its place.
        let above = (reach.above * density).rounded(.up), below = (reach.below * density).rounded(.up)
        let start = CGPoint(x: line.rect.minX * density, y: (line.baseline * density).rounded())
        let left = (box.minX * density).rounded(.down), right = (box.maxX * density).rounded(.up)
        corner = CGPoint(x: left / density, y: (start.y - above) / density)
        size = CGSize(width: (right - left) / density, height: (above + below) / density)
        origin = CGPoint(x: (start.x - left) / density, y: above / density)
        parts = piece.parts.map { Span($0.minX - line.rect.minX, $0.maxX - line.rect.minX) }
        self.density = density
    }

    /// Whether the same parts of a line that looks the same would be drawn just like this, give or take a rounding error.
    func isSame(as other: Look) -> Bool {
        func isSame(_ a: CGFloat, _ b: CGFloat) -> Bool { abs(a - b) < 0.000001 }
        return density == other.density && isSame(size.width, other.size.width) && isSame(size.height, other.size.height)
            && isSame(origin.x, other.origin.x) && isSame(origin.y, other.origin.y) && parts.count == other.parts.count
            && zip(parts, other.parts).allSatisfy { isSame($0.start, $1.start) && isSame($0.end, $1.end) }
    }
}

/// Tells what time it is whenever the screen is about to show something new, for as long as that's wanted.
@MainActor private final class FrameClock {
    private let tell: (TimeInterval) -> Void
    private var link: CADisplayLink?

    init(_ tell: @escaping (TimeInterval) -> Void) { self.tell = tell }

    var isRunning = false {
        didSet {
            guard isRunning != oldValue else { return }
            link?.invalidate()
            link = nil
            guard isRunning else { return }
            let link = CADisplayLink(target: Tick(self), selector: #selector(Tick.tick))
            // It goes on while something is scrolled.
            link.add(to: .main, forMode: .common)
            self.link = link
        }
    }

    /// What the link calls. It keeps that, so it can't be the clock itself, and it stops by itself when that has gone.
    private final class Tick: NSObject {
        private weak var clock: FrameClock?

        init(_ clock: FrameClock) { self.clock = clock }

        @MainActor @objc func tick(_ link: CADisplayLink) {
            guard let clock else { return link.invalidate() }
            clock.tell(link.targetTimestamp)
        }
    }
}
