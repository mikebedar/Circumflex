import UIKit
@testable import Circumflex

/// Text and pages for tests.
enum Sample {
    static let georgia = UIFont(name: "Georgia", size: 14)!

    static func text(_ string: String, font: UIFont = georgia,
                     _ style: (NSMutableParagraphStyle) -> Void = { _ in }) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        style(paragraph)
        return NSAttributedString(string: string, attributes: [.font: font, .paragraphStyle: paragraph])
    }

    private static let sentences = [
        "The quick brown fox jumps over the lazy dog while seven wizards quietly boil enough black ink to print every page. ",
        "Type was once set by hand, a letter at a time, and locked into a frame with wedges and thin strips of lead. ",
        "A compositor could tell from across the room whether a column was even, or whether rivers of white ran down it. ",
        "Pictures came later, and text that ran around them later still, one short line filed to length after another. ",
    ]

    /// `count` paragraphs of plain English, the same every time.
    static func paragraphs(_ count: Int, sentences each: Int = 4) -> String {
        (0..<count).map { paragraph in
            (0..<each).map { sentences[(paragraph + $0) % sentences.count] }.joined().trimmingCharacters(in: .whitespaces)
        }.joined(separator: "\n")
    }
}
