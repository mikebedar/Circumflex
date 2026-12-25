import SwiftUI
import Testing
import UIKit
@testable import Circumflex

@Suite("Attributed strings as stories")
struct AttributedTextTests {
    @Test("UIKit's fonts, colors and paragraph styles are carried over, each to the text it was on")
    func attributes() throws {
        let style = NSMutableParagraphStyle()
        style.alignment = .justified
        style.firstLineHeadIndent = 12
        var first = AttributedString("Plain "), second = AttributedString("and fancy")
        first.uiKit.font = UIFont(name: "Georgia", size: 14)
        second.uiKit.font = UIFont(name: "Georgia-Bold", size: 20)
        second.uiKit.foregroundColor = .red
        second.uiKit.kern = 2
        var text = first + second
        text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

        let story = PageStory(id: "story", text: text, frames: ["frame"], wrapping: .balanced)
        #expect(story.id == "story" && story.frames == ["frame"] && story.wrapping == .balanced)
        #expect(story.text.string == "Plain and fancy")
        #expect(story.text.attribute(.font, at: 0, effectiveRange: nil) as? UIFont == UIFont(name: "Georgia", size: 14))
        #expect(story.text.attribute(.foregroundColor, at: 0, effectiveRange: nil) == nil)
        #expect(story.text.attribute(.font, at: 6, effectiveRange: nil) as? UIFont == UIFont(name: "Georgia-Bold", size: 20))
        #expect(story.text.attribute(.foregroundColor, at: 6, effectiveRange: nil) as? UIColor == .red)
        #expect(story.text.attribute(.kern, at: 6, effectiveRange: nil) as? CGFloat == 2)
        #expect(story.text.attribute(.paragraphStyle, at: 8, effectiveRange: nil) as? NSParagraphStyle == style)
    }

    /// The attributes that reach a story from the first piece of a text.
    private func arrived(_ text: AttributedString) -> [NSAttributedString.Key: Any] {
        PageStory(text: text, frames: []).text.attributes(at: 0, effectiveRange: nil)
    }

    @Test("SwiftUI's lines and spacing arrive as UIKit's")
    func swiftUI() {
        var text = AttributedString("Some words")
        text.swiftUI.underlineStyle = Text.LineStyle(pattern: .dot)
        text.swiftUI.strikethroughStyle = .single
        text.swiftUI.kern = 2
        text.swiftUI.tracking = 1
        text.swiftUI.baselineOffset = 3
        let expected: [NSAttributedString.Key: Any] = [
            .kern: 2.0, .tracking: 1.0, .baselineOffset: 3.0,
            .underlineStyle: NSUnderlineStyle([.single, .patternDot]).rawValue,
            .strikethroughStyle: NSUnderlineStyle.single.rawValue,
        ]
        #expect(NSDictionary(dictionary: arrived(text)) == NSDictionary(dictionary: expected))
    }

    /// Red, green, blue and how opaque it is, where it's light or dark.
    private func parts(of color: UIColor, _ style: UIUserInterfaceStyle) -> [CGFloat] {
        var (red, green, blue, alpha) = (CGFloat(), CGFloat(), CGFloat(), CGFloat())
        color.resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
            .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return [red, green, blue, alpha]
    }

    @Test("SwiftUI's colors are light or dark as what's around the page is, also once the text has been saved and read back",
          arguments: [
              Color.primary, .secondary, .primary.opacity(0.9), .red, .red.opacity(0.5), .accentColor, .white,
              Color(uiColor: .label), Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? .yellow : .brown }),
          ])
    func colors(_ color: Color) throws {
        var text = AttributedString("Some words")
        text.swiftUI.foregroundColor = color
        text.swiftUI.backgroundColor = color
        let story = PageStory(text: text, frames: []).text
        let saved = try NSKeyedArchiver.archivedData(withRootObject: story, requiringSecureCoding: true)
        let read = try #require(try NSKeyedUnarchiver.unarchivedObject(ofClass: NSAttributedString.self, from: saved))
        for (scheme, style) in [(ColorScheme.light, UIUserInterfaceStyle.light), (.dark, .dark)] {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            let expected = parts(of: UIColor(cgColor: color.resolve(in: environment).cgColor), style)
            for text in [story, read] {
                for key in [NSAttributedString.Key.foregroundColor, .backgroundColor] {
                    let arrived = parts(of: try #require(text.attribute(key, at: 0, effectiveRange: nil) as? UIColor), style)
                    #expect(zip(arrived, expected).allSatisfy { abs($0 - $1) < 0.01 }, "\(arrived), not \(expected), \(scheme)")
                }
            }
        }
    }

    @Test("SwiftUI's text styles arrive as UIKit's, plain, bold and italic", arguments: [
        (Font.largeTitle, UIFont.TextStyle.largeTitle), (.title, .title1), (.title2, .title2), (.title3, .title3),
        (.headline, .headline), (.subheadline, .subheadline), (.body, .body), (.callout, .callout), (.footnote, .footnote),
        (.caption, .caption1), (.caption2, .caption2), (.system(.body), .body),
    ], [[], .traitBold, .traitItalic, [.traitBold, .traitItalic]] as [UIFontDescriptor.SymbolicTraits])
    func textStyles(_ style: (font: Font, uiKit: UIFont.TextStyle), _ traits: UIFontDescriptor.SymbolicTraits) throws {
        var text = AttributedString("Some words"), font = style.font
        if traits.contains(.traitBold) { font = font.bold() }
        if traits.contains(.traitItalic) { font = font.italic() }
        text.swiftUI.font = font

        let standard = UITraitCollection(preferredContentSizeCategory: .large)
        let plain = UIFont.preferredFont(forTextStyle: style.uiKit, compatibleWith: standard)
        let all = plain.fontDescriptor.symbolicTraits.union(traits)
        let expected = UIFont(descriptor: try #require(plain.fontDescriptor.withSymbolicTraits(all)), size: plain.pointSize)
        let arrived = try #require(arrived(text)[.font] as? UIFont)
        #expect(arrived.fontName == expected.fontName && arrived.pointSize == expected.pointSize)
    }

    @Test("Any other font of SwiftUI's arrives from iOS 26, and is left out before that")
    func otherFonts() {
        var text = AttributedString("Some words")
        text.swiftUI.font = .custom("Georgia-Bold", fixedSize: 18)
        let font = arrived(text)[.font] as? UIFont
        if #available(iOS 26, *) { #expect(font == UIFont(name: "Georgia-Bold", size: 18)) } else { #expect(font == nil) }
    }

    @available(iOS 26, *)
    @Test("SwiftUI's alignment arrives as a paragraph style, unless there's one of UIKit's", arguments: [
        (AttributedString.TextAlignment.left, NSTextAlignment.left), (.center, .center), (.right, .right),
    ])
    func alignment(_ alignment: AttributedString.TextAlignment, _ expected: NSTextAlignment) {
        var text = AttributedString("Some words")
        text.swiftUI.alignment = alignment
        #expect((arrived(text)[.paragraphStyle] as? NSParagraphStyle)?.alignment == expected)
        text.mergeAttributes(AttributeContainer([.paragraphStyle: NSParagraphStyle.default]))
        #expect((arrived(text)[.paragraphStyle] as? NSParagraphStyle)?.alignment == .natural)
    }

    @Test("Markdown's emphasis is added to whatever font the text has", arguments: [
        (AttributeContainer(), UIFont(name: "Helvetica", size: 12)!),
        (AttributeContainer().font(UIFont(name: "Georgia", size: 20)!), UIFont(name: "Georgia", size: 20)!),
        (AttributeContainer().font(Font.title), UIFont.systemFont(ofSize: 28)),
    ])
    func markdown(_ style: AttributeContainer, _ plain: UIFont) throws {
        var text = try AttributedString(markdown: "plain **bold** *slanted* ***both*** `code` **`loud`** ~~gone~~")
        text.mergeAttributes(style)
        let story = PageStory(text: text, frames: []).text, code = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        for (word, family, traits) in [
            ("bold", plain, .traitBold), ("slanted", plain, .traitItalic), ("both", plain, [.traitBold, .traitItalic]),
            ("code", code, []), ("loud", code, .traitBold), ("gone", plain, []),
        ] as [(String, UIFont, UIFontDescriptor.SymbolicTraits)] {
            let place = (story.string as NSString).range(of: word).location
            let attributes = story.attributes(at: place, effectiveRange: nil), font = try #require(attributes[.font] as? UIFont)
            #expect(font.familyName == family.familyName && font.pointSize == plain.pointSize, "\(word)")
            #expect(font.fontDescriptor.symbolicTraits.intersection([.traitBold, .traitItalic]) == traits, "\(word)")
            #expect((attributes[.strikethroughStyle] as? Int == NSUnderlineStyle.single.rawValue) == (word == "gone"), "\(word)")
        }
    }

    @Test("Where a piece of text has an attribute of SwiftUI's and one of UIKit's, it's UIKit's that arrives")
    func precedence() throws {
        var text = try AttributedString(markdown: "~~Some words~~")
        text.swiftUI.foregroundColor = .red
        text.uiKit.foregroundColor = .blue
        text.swiftUI.font = .title
        text.uiKit.font = UIFont(name: "Georgia", size: 14)
        text.swiftUI.kern = 1
        text.uiKit.kern = 2
        text.uiKit.strikethroughStyle = .double
        let arrived = arrived(text)
        #expect(arrived[.foregroundColor] as? UIColor == .blue && arrived[.font] as? UIFont == UIFont(name: "Georgia", size: 14))
        #expect(arrived[.kern] as? CGFloat == 2 && arrived[.strikethroughStyle] as? Int == NSUnderlineStyle.double.rawValue)
    }

    private static let wrappings = TextWrapping.Mode.allCases.flatMap { mode in
        (0..<8).map { TextWrapping(mode, hyphenates: $0 & 1 > 0, hangsPunctuation: $0 & 2 > 0, spreadsLetters: $0 & 4 > 0) }
    }

    @Test("A paragraph's own wrapping covers the whole paragraph and no more, and is the same on the way back",
          arguments: wrappings)
    func wrapping(_ wrapping: TextWrapping) throws {
        var text = AttributedString("A headline\nAnd what it’s about.")
        text[try #require(text.range(of: "head"))].textWrapping = wrapping
        let converted = PageStory(text: text, frames: []).text
        var covered = NSRange()
        let arrived = converted.attribute(.textWrapping, at: 0, effectiveRange: &covered) as? TextWrapping
        #expect(arrived == wrapping && covered == NSRange(location: 0, length: 11))
        #expect(converted.attribute(.textWrapping, at: 11, effectiveRange: nil) == nil)
        #expect(try AttributedString(converted, including: \.circumflex).runs[\.textWrapping].map(\.0) == [wrapping, nil])
    }

    @Test("A wrapping survives being saved and read back")
    func coding() throws {
        var text = AttributedString("A headline")
        text.textWrapping = TextWrapping(.balanced, hyphenates: true)
        let encoder = JSONEncoder(), decoder = JSONDecoder()
        struct Saved: Codable {
            @CodableConfiguration(from: \.circumflex) var text = AttributedString()
        }
        let saved = try encoder.encode(Saved(text: text))
        #expect(try decoder.decode(Saved.self, from: saved).text.textWrapping == TextWrapping(.balanced, hyphenates: true))
    }

    @Test("Part of an attributed string can be a story too")
    func part() throws {
        var text = AttributedString("Leave this out. Keep this.")
        text.swiftUI.kern = 2
        let range = try #require(text.range(of: "Keep this.")), story = PageStory(text: text[range], frames: []).text
        #expect(story.string == "Keep this." && story.attribute(.kern, at: 0, effectiveRange: nil) as? CGFloat == 2)
    }

    @Test("Text without a style of its own can't upset it", arguments: ["", "\n", "👩‍👩‍👧‍👦 é\u{2028}ü", "\u{FFFC}"])
    func oddities(_ string: String) {
        #expect(PageStory(text: AttributedString(string), frames: []).text.string == string)
    }
}
