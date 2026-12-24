import Foundation

/// Where a text's words can be broken with a hyphen, in one language.
///
/// It's TextKit that sets the hyphen, so the places have to be ones that it would think of. It asks Core Foundation too.
struct Hyphenation {
    private let string: CFString
    private let locale: CFLocale
    private let words: CFStringTokenizer

    /// `nil` if the system can't hyphenate the language.
    init?(of string: NSString, language: String) {
        self.string = string
        locale = Locale(identifier: language) as CFLocale
        guard CFStringIsHyphenationAvailableForLocale(locale) else { return nil }
        let whole = CFRange(location: 0, length: string.length)
        words = CFStringTokenizerCreate(nil, string, whole, kCFStringTokenizerUnitWordBoundary, nil)
    }

    /// The places in part of the text, in order, that leave at least two letters at the end of a line and three at the start of
    /// the next. With each is where the letters of the word it's in end.
    func points(in range: Range<Int>) -> [(offset: Int, wordEnd: Int)] {
        guard range.count >= 5 else { return [] }
        var points: [(offset: Int, wordEnd: Int)] = []
        var token = CFStringTokenizerGoToTokenAtIndex(words, range.lowerBound)
        while !token.isEmpty {
            let word = CFStringTokenizerGetCurrentTokenRange(words), start = max(word.location, range.lowerBound)
            let end = word.location + word.length, letters = CFRange(location: start, length: end - start), found = points.count
            guard start < range.upperBound else { break }
            var next = end - 2
            while next > start + 2 {
                next = CFStringGetHyphenationLocationBeforeIndex(string, next, letters, 0, locale, nil)
                guard next != kCFNotFound, next >= start + 2 else { break }
                points.insert((next, end), at: found)
            }
            token = CFStringTokenizerAdvanceToNextToken(words)
        }
        return points
    }
}
