import UIKit

/// Sets a story in the largest type that there's room for, if that's what it asks for (``PageStory/scaling``).
///
/// One that doesn't goes straight to its ``RoomMaker``. For one that does, the same text is set at one size after another, each
/// time by one of those that only ever sees that size and knows nothing of the others. From one moment to the next it's mostly
/// the same size again, and it takes two of them to be sure of that.
final class TypeFitter {
    /// The sizes there are to choose from, from the smallest to the largest. They're so close together that nobody can tell two
    /// neighbors apart.
    private struct Sizes: Equatable {
        private let least: CGFloat, most: CGFloat
        let count: Int

        init(_ scaling: ClosedRange<CGFloat>) {
            // Anything beyond that is a mistake, and type of no size at all would be no use to anyone.
            let scaling = scaling.clamped(to: 0.01...100)
            (least, most) = (scaling.lowerBound, scaling.upperBound)
            count = 1 + Int((log(most / least) / log(1.015)).rounded(.up))
        }

        /// How much larger than it's written the text is at a size. It goes on beyond the largest.
        func scale(_ size: Int) -> CGFloat {
            size == count - 1 ? most : least * pow(most / least, CGFloat(size) / CGFloat(count - 1))
        }

        /// The size that comes closest to a scale.
        func size(for scale: CGFloat) -> Int {
            guard count > 1, scale > least else { return 0 }
            return Int((log(min(scale, most) / least) / log(most / least) * CGFloat(count - 1)).rounded())
        }
    }

    /// The text at one size.
    private struct Setting {
        let composer: RoomMaker
        /// The story as the app has it, and at this size.
        let source: PageStory, story: PageStory
        /// The layout that it was last tried for.
        let use: Int
    }

    private let asWritten = RoomMaker()
    private var sizes = Sizes(1...1)
    /// The sizes that were tried last.
    private var settings: [Int: Setting] = [:]
    /// The size that was chosen last, for what text, and how much room there was when that last changed: the side of a square
    /// that's as large as all of the columns.
    private var last: (size: Int, text: NSString, room: CGFloat)?
    /// Whether the text was only changed a little the last time it changed, and its frames haven't changed much since then.
    private var isBeingWritten = false
    private var uses = 0

    /// While a text is being written it's set this much smaller than it could be, in steps from one size to the next. It's about an
    /// eighth.
    private static let reserve = 8

    func compose(_ story: PageStory, in frames: [FlowFrame]) -> StoryFlow {
        guard story.scaling != 1...1 else { return asWritten.compose(story, in: frames) }
        let sizes = Sizes(story.scaling), string = story.text.string as NSString
        if sizes != self.sizes { (settings, last, isBeingWritten, self.sizes) = ([:], nil, false, sizes) }
        var room = frames.flatMap { $0.columnRects(isRightToLeft: false) }.map { $0.width * $0.height }.reduce(0, +).squareRoot()
        if let last, !last.text.isEqual(to: string as String) {
            isBeingWritten = TextEdit.isWriting(last.text, string)
        } else if let last {
            // If it's the frames that get larger or smaller, the type goes along with that.
            if abs(room - last.room) > last.room / 12 { isBeingWritten = false }
            room = last.room
        }
        uses += 1

        var flows: [Int: StoryFlow] = [:]
        func flow(_ size: Int) -> StoryFlow {
            if let flow = flows[size] { return flow }
            let flow = compose(story, at: size, in: frames)
            flows[size] = flow
            return flow
        }
        func fits(_ size: Int) -> Bool { !flow(size).isOverset }

        let start = last?.size ?? sizes.size(for: 1), top = sizes.count - 1, reserve = isBeingWritten ? Self.reserve : 0
        var size = start
        // Every word moves when the size changes. So while a text is being written it keeps its size, until it doesn't fit any
        // more or there's clearly room for a larger one.
        if !(isBeingWritten && fits(start) && (start == top || !fits(start + 2 * reserve))) {
            let guess = sizes.size(for: sizes.scale(start) * flow(start).growth), isFar = abs(guess - start) > 4
            let most = Self.largest(of: sizes.count + reserve, near: isFar ? guess : start, fits: fits)
            // If it's too much even for the smallest, that's what it gets, and some of it is left over.
            size = max(0, min(top, most - reserve))
        }
        let best = flow(size)
        last = (size, string, room)
        while settings.count > 16, let oldest = settings.min(by: { $0.value.use < $1.value.use }) { settings[oldest.key] = nil }
        // The app hears of its own text, whatever size that's set at.
        return StoryFlow(id: story.id, frames: best.frames, oversetRange: best.oversetRange, text: story.text)
    }

    private func compose(_ story: PageStory, at size: Int, in frames: [FlowFrame]) -> StoryFlow {
        let known = settings[size]
        var scaled = story
        if let known, story.isSet(like: known.source) {
            scaled.text = known.story.text
        } else {
            scaled.text = story.text.scaled(by: sizes.scale(size))
        }
        let setting = Setting(composer: known?.composer ?? RoomMaker(), source: story, story: scaled, use: uses)
        settings[size] = setting
        return setting.composer.compose(scaled, in: frames)
    }

    /// The largest of some sizes that fits, or -1 if none does. The nearer it is to the guess, the fewer are tried.
    static func largest(of count: Int, near guess: Int, fits: (Int) -> Bool) -> Int {
        var low = -1, high = count, next = min(max(0, guess), count - 1), stride = 1
        while high - low > 1 {
            if fits(next) { low = next } else { high = next }
            // It goes away from the guess in longer and longer strides until the answer lies between two sizes, and then it halves
            // what's between them.
            if low < 0 {
                next = max(0, high - stride)
            } else {
                next = high == count ? min(low + stride, count - 1) : (low + high) / 2
            }
            stride *= 2
        }
        return low
    }
}

private extension StoryFlow {
    /// Roughly how much larger the text could be and still fit, or how much smaller it would have to be.
    var growth: CGFloat {
        if let oversetRange { return max(0.05, sqrt(CGFloat(oversetRange.location) / CGFloat(max(1, text.length)))) }
        var room: CGFloat = 0, taken: CGFloat = 0, isBehind = true
        for column in frames.flatMap(\.columns).reversed() {
            room += column.rect.width * column.rect.height
            guard let foot = column.lines.last?.rect.maxY else { continue }
            // All of a column is taken if the text goes on in another one.
            taken += column.rect.width * (isBehind ? foot - column.rect.minY : column.rect.height)
            isBehind = false
        }
        return taken > 0 ? min(20, sqrt(room / taken)) : 20
    }
}

private extension TextEdit {
    /// Whether one text is another that somebody goes on writing, and not one that has taken its place. It's another word or two
    /// then, or a small part of it all. After more than that the size changes nearly every time anyway, so it may as well be right.
    static func isWriting(_ old: NSString, _ new: NSString) -> Bool {
        let shorter = min(old.length, new.length), kept = TextEdit(from: old, to: new).kept
        return kept * 2 > shorter && max(old.length, new.length) - kept <= max(20, shorter / 12)
    }
}

// MARK: Text at another size

extension NSAttributedString {
    /// The same text this many times as large, with everything in it that goes by its size.
    func scaled(by scale: CGFloat) -> NSAttributedString {
        guard scale != 1 else { return self }
        let text = NSMutableAttributedString(attributedString: self)
        enumerateAttributes(in: NSRange(location: 0, length: length)) { attributes, range, _ in
            var scaled = attributes
            let font = attributes[.font] as? UIFont ?? .ofTextWithoutOne, style = attributes[.paragraphStyle] as? NSParagraphStyle
            scaled[.font] = font.withSize(font.pointSize * scale)
            scaled[.paragraphStyle] = (style ?? .default).scaled(by: scale)
            for key in [NSAttributedString.Key.kern, .tracking, .baselineOffset] {
                if let distance = attributes[key] as? NSNumber { scaled[key] = distance.doubleValue * scale }
            }
            if let shadow = (attributes[.shadow] as? NSShadow)?.copy() as? NSShadow {
                shadow.shadowOffset = CGSize(width: shadow.shadowOffset.width * scale, height: shadow.shadowOffset.height * scale)
                shadow.shadowBlurRadius *= scale
                scaled[.shadow] = shadow
            }
            if let picture = attributes[.attachment] as? NSTextAttachment {
                scaled[.attachment] = ScaledPicture(picture, attributes, by: scale)
            }
            text.setAttributes(scaled, range: range)
        }
        return text
    }
}

private extension NSParagraphStyle {
    func scaled(by scale: CGFloat) -> NSParagraphStyle {
        guard let style = mutableCopy() as? NSMutableParagraphStyle else { return self }
        style.lineSpacing *= scale
        style.paragraphSpacing *= scale
        style.paragraphSpacingBefore *= scale
        style.firstLineHeadIndent *= scale
        style.headIndent *= scale
        style.tailIndent *= scale
        style.minimumLineHeight *= scale
        style.maximumLineHeight *= scale
        style.defaultTabInterval *= scale
        style.tabStops = tabStops.map { NSTextTab(textAlignment: $0.alignment, location: $0.location * scale, options: $0.options) }
        return style
    }
}

/// A picture in the text, as many times as large as the text is.
final class ScaledPicture: NSTextAttachment, StandIn {
    let original: NSTextAttachment
    private let scale: CGFloat
    /// What the text around it is like at the size it's written. A picture can go by that.
    private let attributes: [NSAttributedString.Key: Any]

    init(_ original: NSTextAttachment, _ attributes: [NSAttributedString.Key: Any], by scale: CGFloat) {
        (self.original, self.attributes, self.scale) = (original, attributes, scale)
        super.init(data: original.contents, ofType: original.fileType)
        (image, bounds) = (original.image, original.bounds)
        lineLayoutPadding = original.lineLayoutPadding * scale
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Texts share attributes that are equal. So if the app has changed the picture, this has to be another one, or a new text
    /// would go on with the old one.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? ScaledPicture else { return false }
        return other.original === original && other.scale == scale && AttachmentLook(other) == AttachmentLook(self)
    }

    override var hash: Int { original.hash }

    override func attachmentBounds(for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation,
                                   textContainer: NSTextContainer?, proposedLineFragment line: CGRect,
                                   position: CGPoint) -> CGRect {
        let smaller = CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)
        return original.attachmentBounds(for: self.attributes, location: location, textContainer: textContainer,
                                         proposedLineFragment: line.applying(smaller), position: position.applying(smaller))
            .applying(CGAffineTransform(scaleX: scale, y: scale))
    }

    override func image(for bounds: CGRect, attributes: [NSAttributedString.Key: Any], location: any NSTextLocation,
                        textContainer: NSTextContainer?) -> UIImage? {
        original.image(for: bounds, attributes: self.attributes, location: location, textContainer: textContainer)
    }
}
