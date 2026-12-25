import Testing
import UIKit
@testable import Circumflex

@Suite("A wrapping in an attributed string")
struct TextWrappingTests {
    private static let every = TextWrapping.Mode.allCases.flatMap { mode in
        (0..<8).map { TextWrapping(mode, hyphenates: $0 & 1 > 0, hangsPunctuation: $0 & 2 > 0, spreadsLetters: $0 & 4 > 0) }
    }

    private static func headline(_ value: Any) -> NSAttributedString {
        let text = NSMutableAttributedString(attributedString: Sample.text("A headline\nand some text"))
        text.addAttribute(.textWrapping, value: value, range: NSRange(location: 0, length: 11))
        return text
    }

    @Test("Text can be archived with the wrappings it has, and comes back the same", arguments: every)
    func archive(wrapping: TextWrapping) throws {
        let text = Self.headline(wrapping)
        let data = try NSKeyedArchiver.archivedData(withRootObject: text, requiringSecureCoding: true)
        let back = try #require(try NSKeyedUnarchiver.unarchivedObject(ofClass: NSAttributedString.self, from: data))
        #expect(back.attribute(.textWrapping, at: 0, effectiveRange: nil) as? TextWrapping == wrapping)
        #expect(back.attribute(.textWrapping, at: 11, effectiveRange: nil) == nil)
        #expect(back.isEqual(to: text))
    }

    @Test("Two wrappings are the same in text if they're the same by themselves")
    func equality() {
        for (number, wrapping) in Self.every.enumerated() {
            let same = Self.every.indices.filter { Self.headline(Self.every[$0]).isEqual(to: Self.headline(wrapping)) }
            #expect(same == [number])
        }
    }

    @Test("What isn't a wrapping is taken no notice of", arguments: ["", " ", "hyphenates", "fancy hyphenates"])
    func nonsense(string: String) {
        let page = { (text: NSAttributedString) in
            PageLayout(size: CGSize(width: 90, height: 300),
                       items: [.text(id: "a", frame: CGRect(x: 0, y: 0, width: 90, height: 300))],
                       stories: [PageStory(id: "s", text: text, frames: ["a"], wrapping: .character)])
        }
        let text = Self.headline(string), plain = NSMutableAttributedString(attributedString: text)
        plain.removeAttribute(.textWrapping, range: NSRange(location: 0, length: plain.length))
        #expect(text.attribute(.textWrapping, at: 0, effectiveRange: nil) as? TextWrapping == nil)
        let lines = [text, plain].map { PageComposer().compose(page($0)).stories[0].lines.map(\.text) }
        #expect(lines[0].count > 1 && lines[0] == lines[1])
    }
}
