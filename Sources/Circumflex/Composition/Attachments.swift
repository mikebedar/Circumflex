import CoreText
import UIKit

/// The pictures in a paragraph's text, and how much room they take up.
struct Attachments {
    /// The bounds of each one by its offset in the text, measured from where it sits on the baseline.
    let bounds: [Int: CGRect]
    /// The offsets of those that made themselves fit the line they were offered.
    private let fitted: [Int]

    /// A line that's wide enough for anything.
    static let plenty: CGFloat = 10_000_000

    /// `width` is how wide a line they're offered, for those that make themselves fit one.
    init(in text: NSAttributedString, offering width: CGFloat = plenty) {
        var bounds: [Int: CGRect] = [:], fitted: [Int] = []
        let string = text.string as NSString
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            guard let attachment = value as? NSTextAttachment else { return }
            let nowhere = NSTextContentStorage().documentRange.location
            for offset in range.location..<NSMaxRange(range) where string.character(at: offset) == 0xFFFC {
                // This is what TextKit asks. An attachment's own `bounds` can be zero when it isn't really.
                func size(offering width: CGFloat) -> CGRect {
                    let bounds = attachment.attachmentBounds(
                        for: text.attributes(at: offset, effectiveRange: nil), location: nowhere, textContainer: nil,
                        proposedLineFragment: CGRect(x: 0, y: 0, width: width, height: Self.plenty), position: .zero)
                    return bounds.isFinite ? bounds : .zero
                }
                let own = size(offering: width)
                bounds[offset] = own
                if width != Self.plenty, own != size(offering: Self.plenty) { fitted.append(offset) }
            }
        }
        self.bounds = bounds
        self.fitted = fitted
    }

    /// The text with the pictures that made themselves fit kept as large as they were then. TextKit would offer them all the
    /// width of its container, and ours goes on for ever.
    func fixed(in text: NSAttributedString) -> NSAttributedString {
        guard !fitted.isEmpty else { return text }
        let fixed = NSMutableAttributedString(attributedString: text)
        for offset in fitted {
            guard let picture = text.attribute(.attachment, at: offset, effectiveRange: nil) as? NSTextAttachment,
                  let bounds = bounds[offset] else { continue }
            fixed.addAttribute(.attachment, value: FittedPicture(picture, bounds), range: NSRange(location: offset, length: 1))
        }
        return fixed
    }

    /// The text with the widths of its pictures marked in a way that Core Text understands.
    func measurable(_ text: NSAttributedString) -> NSAttributedString {
        guard !bounds.isEmpty else { return text }
        let marked = NSMutableAttributedString(attributedString: text)
        for (offset, bounds) in bounds {
            var callbacks = CTRunDelegateCallbacks(
                version: kCTRunDelegateCurrentVersion, dealloc: { $0.deallocate() },
                getAscent: { _ in 0 }, getDescent: { _ in 0 }, getWidth: { $0.load(as: CGFloat.self) })
            let width = UnsafeMutablePointer<CGFloat>.allocate(capacity: 1)
            width.initialize(to: bounds.width)
            guard let delegate = CTRunDelegateCreate(&callbacks, width) else { continue }
            marked.addAttribute(NSAttributedString.Key(kCTRunDelegateAttributeName as String), value: delegate,
                                range: NSRange(location: offset, length: 1))
        }
        return marked
    }
}

/// A picture that takes the place of one the app made.
protocol StandIn: NSTextAttachment {
    var original: NSTextAttachment { get }
}

extension NSTextAttachment {
    /// The picture as the app made it.
    var asMade: NSTextAttachment { (self as? any StandIn)?.original.asMade ?? self }
}

/// A picture in the text, as large as it made itself to fit a line.
final class FittedPicture: NSTextAttachment, StandIn {
    let original: NSTextAttachment
    private let fitted: CGRect

    init(_ original: NSTextAttachment, _ bounds: CGRect) {
        self.original = original
        fitted = bounds
        super.init(data: nil, ofType: nil)
        lineLayoutPadding = original.lineLayoutPadding
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// The same picture made the same size is the same.
    override func isEqual(_ object: Any?) -> Bool {
        guard let other = object as? FittedPicture else { return false }
        return other.original === original && other.fitted == fitted
    }

    override var hash: Int { original.hash }

    override func attachmentBounds(for attributes: [NSAttributedString.Key: Any], location: any NSTextLocation,
                                   textContainer: NSTextContainer?, proposedLineFragment: CGRect, position: CGPoint) -> CGRect {
        fitted
    }

    override func image(for bounds: CGRect, attributes: [NSAttributedString.Key: Any], location: any NSTextLocation,
                        textContainer: NSTextContainer?) -> UIImage? {
        original.image(for: bounds, attributes: attributes, location: location, textContainer: textContainer)
    }
}

private extension CGRect {
    var isFinite: Bool { [minX, minY, width, height].allSatisfy(\.isFinite) }
}
