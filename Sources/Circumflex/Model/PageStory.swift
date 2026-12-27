import UIKit

/// A run of text, and the chain of frames it flows through.
///
/// The text fills the first frame's columns, then the second frame's, and so on. Whatever doesn't fit in the last one is
/// overset: it's kept, but it doesn't show until there's room for it.
public struct PageStory: Identifiable, Equatable, Sendable {
    public typealias ID = String

    public let id: ID
    /// The text, styled as you'd style it for a text view. A copy is kept, so changing a mutable string afterwards has no
    /// effect until you set it again. The same goes for an attachment, for instance when its image has been loaded.
    public var text: NSAttributedString {
        get { frozen.value }
        set { frozen = Frozen(newValue) }
    }
    /// The text frames the story flows through, in reading order.
    public var frames: [PageItem.ID]
    /// How lines are broken, except in paragraphs that have a ``Foundation/NSAttributedString/Key/textWrapping`` of their own.
    public var wrapping: TextWrapping
    /// How much smaller and how much larger than it's written the text can be, so that it fills its frames. It's set in the largest
    /// type at which all of it fits, and `1...1` leaves it as it is.
    ///
    /// Everything about the text keeps its proportions. A headline stays as much larger than the rest as it is, and the space
    /// between lines, indents, tab stops and pictures in the text get larger and smaller with the letters.
    ///
    /// Every word moves when the size changes. So while the text is being written, a few words at a time, its size stays the
    /// same until something doesn't fit any more, and then it gets as much as an eighth smaller than it would have to. It's
    /// fitted exactly again when more of the text changes, or when the frames get a good deal larger or smaller.
    public var scaling: ClosedRange<CGFloat>

    private var frozen: Frozen

    public init(id: ID = UUID().uuidString, text: NSAttributedString, frames: [PageItem.ID],
                wrapping: TextWrapping = .standard, scaling: ClosedRange<CGFloat> = 1...1) {
        self.id = id
        self.frames = frames
        self.wrapping = wrapping
        self.scaling = scaling
        frozen = Frozen(text)
    }

    /// Whether it has the same text as another story, set the same way, wherever that goes.
    func isSet(like other: PageStory?) -> Bool { frozen == other?.frozen && wrapping == other?.wrapping }

    /// An immutable copy, which is what makes it safe to share.
    private struct Frozen: Equatable, @unchecked Sendable {
        let value: NSAttributedString
        private let attachments: [AttachmentLook]

        init(_ text: NSAttributedString) {
            value = text.copy() as? NSAttributedString ?? NSAttributedString()
            attachments = AttachmentLook.all(in: value)
        }

        static func == (a: Frozen, b: Frozen) -> Bool {
            (a.value === b.value || a.value.isEqual(to: b.value)) && a.attachments == b.attachments
        }
    }
}

/// What an attachment looked like when it was set. It's an object, so it can change while the text it's in stays the same.
struct AttachmentLook: Equatable {
    private let bounds: CGRect
    private let image: UIImage?
    private let contents: Data?

    init(_ attachment: NSTextAttachment) {
        (bounds, image, contents) = (attachment.bounds, attachment.image, attachment.contents)
    }

    static func all(in text: NSAttributedString) -> [AttachmentLook] {
        var all: [AttachmentLook] = []
        text.enumerateAttribute(.attachment, in: NSRange(location: 0, length: text.length)) { value, _, _ in
            guard let attachment = value as? NSTextAttachment else { return }
            all.append(AttachmentLook(attachment))
        }
        return all
    }
}
