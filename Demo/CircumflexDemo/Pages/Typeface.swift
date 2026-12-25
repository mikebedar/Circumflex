import Circumflex
import UIKit

/// The type on the demo's pages: Baskerville to read, whose ampersand is the one on the jar, and Gill Sans for labels.
enum Typeface {
    static func serif(_ size: CGFloat) -> UIFont { font("Baskerville", size) }
    static func italic(_ size: CGFloat) -> UIFont { font("Baskerville-Italic", size) }
    static func display(_ size: CGFloat) -> UIFont { font("Baskerville-SemiBold", size) }
    static func label(_ size: CGFloat) -> UIFont { font("GillSans-SemiBold", size) }
    static func sans(_ size: CGFloat) -> UIFont { font("GillSans", size) }

    private static func font(_ name: String, _ size: CGFloat) -> UIFont {
        UIFont(name: name, size: size) ?? .systemFont(ofSize: size)
    }
}

/// The colors on the pages: ink, the clay of the jar, a gray for what matters less, and a pale tint for panels.
extension UIColor {
    static let ink = UIColor(red: 0.13, green: 0.11, blue: 0.10, alpha: 1)
    static let clay = UIColor(red: 0.69, green: 0.30, blue: 0.13, alpha: 1)
    static let faint = UIColor(red: 0.42, green: 0.38, blue: 0.36, alpha: 1)
    static let tint = UIColor(red: 0.968, green: 0.937, blue: 0.900, alpha: 1)
}

extension NSAttributedString {
    /// Text in one style, on a fixed leading.
    static func styled(_ text: String, _ font: UIFont, leading: CGFloat, color: UIColor = .ink, tracking: CGFloat = 0,
                       alignment: NSTextAlignment = .left, indent: CGFloat = 0, spaceBefore: CGFloat = 0,
                       spaceAfter: CGFloat = 0) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = alignment
        style.firstLineHeadIndent = indent
        style.paragraphSpacingBefore = spaceBefore
        style.paragraphSpacing = spaceAfter
        style.minimumLineHeight = leading
        style.maximumLineHeight = leading
        var attributes: [Key: Any] = [.font: font, .foregroundColor: color, .paragraphStyle: style]
        if tracking != 0 { attributes[.kern] = tracking }
        return NSAttributedString(string: text, attributes: attributes)
    }

    /// A small label in spaced capitals.
    static func label(_ text: String, color: UIColor = .clay, alignment: NSTextAlignment = .left,
                      spaceAfter: CGFloat = 0) -> NSAttributedString {
        styled(text.uppercased(), Typeface.label(7.5), leading: 10, color: color, tracking: 1.1, alignment: alignment,
               spaceAfter: spaceAfter)
    }

    /// Things to try, one to a paragraph, under a label that says so.
    static func suggestions(_ text: String) -> NSAttributedString {
        .label("Try it\n", spaceAfter: 5) + .styled(text, Typeface.sans(10), leading: 13, spaceAfter: 4)
    }

    /// Text to read in the demo's own typeface.
    static func body(_ text: String, size: CGFloat = 10.8, leading: CGFloat = 13,
                     alignment: NSTextAlignment = .justified) -> NSAttributedString {
        prose(text, Typeface.serif(size), leading: leading, alignment: alignment, indent: 1)
    }

    /// Text to read: justified, with every paragraph but the first one indented by so many times the size of the type.
    static func prose(_ text: String, _ font: UIFont, leading: CGFloat, color: UIColor = .ink,
                      alignment: NSTextAlignment = .justified, indent: CGFloat = 1.2) -> NSAttributedString {
        let paragraphs = text.split(separator: "\n"), all = NSMutableAttributedString()
        for (index, paragraph) in paragraphs.enumerated() {
            all.append(.styled(paragraph + (index == paragraphs.count - 1 ? "" : "\n"), font, leading: leading, color: color,
                               alignment: alignment, indent: index == 0 ? 0 : font.pointSize * indent))
        }
        return all
    }

    /// The same text with one letter closer to the next.
    func tightened(at index: Int, by amount: CGFloat) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: self)
        text.addAttribute(.kern, value: -amount, range: NSRange(location: index, length: 1))
        return text
    }

    /// The same text with tab stops in every paragraph.
    func withTabs(_ stops: [NSTextTab]) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: self), all = NSRange(location: 0, length: length)
        text.enumerateAttribute(.paragraphStyle, in: all) { value, range, _ in
            let style = NSMutableParagraphStyle()
            style.setParagraphStyle(value as? NSParagraphStyle ?? .default)
            style.tabStops = stops
            text.addAttribute(.paragraphStyle, value: style, range: range)
        }
        return text
    }

    static func + (a: NSAttributedString, b: NSAttributedString) -> NSAttributedString {
        let both = NSMutableAttributedString(attributedString: a)
        both.append(b)
        return both
    }
}

extension PageItem {
    /// A line or a panel: a picture of one color, pulled to the shape of its box. Text takes no notice of it.
    static func filled(_ id: ID, _ color: UIColor, frame: CGRect) -> PageItem {
        let label = min(frame.width, frame.height) < 3 ? "Rule" : "Panel"
        return .picture(id: id, image: .plain(color, label), frame: frame, scaling: .stretch, runaround: nil)
    }

    /// The same item, with something to say about its picture to someone who can't see it.
    func labeled(_ label: String?) -> PageItem {
        picture?.image.accessibilityLabel = label
        return self
    }
}

extension TextWrapping {
    /// How the pages set text to read.
    static let bookish = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)
}
