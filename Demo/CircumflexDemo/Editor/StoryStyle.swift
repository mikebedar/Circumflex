import Circumflex
import UIKit

/// Styling a whole story at once, keeping the differences between its parts.
extension PageStory {
    /// The alignment most of the text has: on the left, if it doesn't say. Setting it aligns all of the text.
    var alignment: NSTextAlignment {
        get {
            let alignment = mostCommon(.paragraphStyle, as: NSParagraphStyle.self)?.alignment ?? .natural
            return alignment == .natural ? .left : alignment
        }
        set { changeParagraphStyles { $0.alignment = newValue } }
    }

    /// The size most of the text has. Setting it changes the rest in proportion, and the space between lines with it.
    var pointSize: CGFloat {
        get { mostCommon(.font, as: UIFont.self)?.pointSize ?? UIFont.systemFontSize }
        set {
            let factor = newValue / pointSize
            guard factor.isFinite, factor > 0, factor != 1 else { return }
            let styled = NSMutableAttributedString(attributedString: text)
            styled.enumerateAttribute(.font, in: NSRange(location: 0, length: styled.length)) { font, range, _ in
                guard let font = font as? UIFont else { return }
                styled.addAttribute(.font, value: font.withSize(font.pointSize * factor), range: range)
            }
            text = styled
            changeParagraphStyles {
                $0.minimumLineHeight *= factor
                $0.maximumLineHeight *= factor
                $0.firstLineHeadIndent *= factor
                $0.paragraphSpacing *= factor
                $0.paragraphSpacingBefore *= factor
            }
        }
    }

    private func mostCommon<Value: Hashable>(_ key: NSAttributedString.Key, as type: Value.Type) -> Value? {
        var lengths: [Value: Int] = [:]
        text.enumerateAttribute(key, in: NSRange(location: 0, length: text.length)) { value, range, _ in
            if let value = value as? Value { lengths[value, default: 0] += range.length }
        }
        return lengths.max { $0.value < $1.value }?.key
    }

    private mutating func changeParagraphStyles(_ change: (NSMutableParagraphStyle) -> Void) {
        let styled = NSMutableAttributedString(attributedString: text)
        styled.enumerateAttribute(.paragraphStyle, in: NSRange(location: 0, length: styled.length)) { value, range, _ in
            guard let style = (value as? NSParagraphStyle ?? .default).mutableCopy() as? NSMutableParagraphStyle else { return }
            change(style)
            styled.addAttribute(.paragraphStyle, value: style, range: range)
        }
        text = styled
    }

    /// Replaces some of the characters. New ones look like those around them, or like `style` when there's no text left.
    mutating func replaceCharacters(in range: NSRange, with string: String, style: [NSAttributedString.Key: Any]) {
        guard range.location >= 0, NSMaxRange(range) <= text.length else { return }
        let changed = NSMutableAttributedString(attributedString: text)
        if range.length == text.length {
            let style = text.length > 0 ? text.attributes(at: 0, effectiveRange: nil) : style
            changed.setAttributedString(NSAttributedString(string: string, attributes: style))
        } else {
            changed.replaceCharacters(in: range, with: string)
        }
        text = changed
    }
}
