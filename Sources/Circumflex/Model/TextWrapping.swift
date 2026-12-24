import Foundation

/// How a story's lines are broken.
///
/// A story has one wrapping, and any paragraph can have its own: put a `TextWrapping` in the paragraph's
/// ``Foundation/NSAttributedString/Key/textWrapping`` attribute to balance a headline above text that's set another way.
public struct TextWrapping: Hashable, Codable, Sendable {
    public enum Mode: String, Hashable, Codable, Sendable, CaseIterable {
        /// Each line takes as many words as fit it.
        case standard
        /// Lines are made as close to the same length as they can be, without using more of them. For headlines, captions
        /// and pull quotes.
        case balanced
        /// Breaks are chosen for the paragraph as a whole, so that no line is much looser than its neighbors and the last
        /// one isn't a stranded word. For body text, and best for justified text.
        case optimal
        /// Lines are filled to the last character that fits, wherever that is in a word.
        case character
    }

    public var mode: Mode
    /// Whether words may be hyphenated at the ends of lines.
    public var hyphenates: Bool
    /// Whether punctuation at the edges of a column hangs outside it, so that the edge looks straighter than it is.
    public var hangsPunctuation: Bool
    /// Whether the letters of a very loose justified line are spread apart too, as TextKit does by itself. Otherwise only the
    /// spaces between its words get wider, and a word that has a line to itself stays as it is.
    public var spreadsLetters: Bool

    public init(_ mode: Mode = .standard, hyphenates: Bool = false, hangsPunctuation: Bool = false,
                spreadsLetters: Bool = false) {
        self.mode = mode
        self.hyphenates = hyphenates
        self.hangsPunctuation = hangsPunctuation
        self.spreadsLetters = spreadsLetters
    }

    public static let standard = TextWrapping(.standard)
    public static let balanced = TextWrapping(.balanced)
    public static let optimal = TextWrapping(.optimal)
    public static let character = TextWrapping(.character)
}

/// In an attributed string, a wrapping is kept as a string that says what it is, like "optimal hyphenates". A Swift value would
/// keep the text from being archived.
extension TextWrapping: _ObjectiveCBridgeable {
    private static let options: [(name: Substring, isOn: WritableKeyPath<TextWrapping, Bool> & Sendable)] = [
        ("hyphenates", \.hyphenates), ("hangsPunctuation", \.hangsPunctuation), ("spreadsLetters", \.spreadsLetters),
    ]

    public func _bridgeToObjectiveC() -> NSString {
        let options = Self.options.filter { self[keyPath: $0.isOn] }.map(\.name)
        return ([mode.rawValue[...]] + options).joined(separator: " ") as NSString
    }

    public static func _conditionallyBridgeFromObjectiveC(_ source: NSString, result: inout TextWrapping?) -> Bool {
        let words = (source as String).split(separator: " ")
        result = words.first.flatMap { Mode(rawValue: String($0)) }.map { TextWrapping($0) }
        for option in options where words.dropFirst().contains(option.name) { result?[keyPath: option.isOn] = true }
        return result != nil
    }

    public static func _forceBridgeFromObjectiveC(_ source: NSString, result: inout TextWrapping?) {
        _ = _conditionallyBridgeFromObjectiveC(source, result: &result)
    }

    public static func _unconditionallyBridgeFromObjectiveC(_ source: NSString?) -> TextWrapping {
        var wrapping: TextWrapping?
        if let source { _forceBridgeFromObjectiveC(source, result: &wrapping) }
        return wrapping ?? .standard
    }
}

extension NSAttributedString.Key {
    /// A ``TextWrapping`` for the paragraph it's applied to, in place of the story's.
    public static let textWrapping = NSAttributedString.Key("CircumflexTextWrapping")
}
