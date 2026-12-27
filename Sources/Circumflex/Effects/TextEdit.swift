import Foundation

/// What two texts have in common: how they begin, and how they end.
struct TextEdit {
    /// How many characters come before the place where they differ, and how many after it.
    private let before: Int, after: Int
    /// How long they are.
    private let old: Int, new: Int

    init(from old: NSString, to new: NSString) {
        let a = old.characters, b = new.characters, shorter = min(a.count, b.count)
        var before = 0, after = 0
        while before < shorter, a[before] == b[before] { before += 1 }
        while after < shorter - before, a[a.count - 1 - after] == b[b.count - 1 - after] { after += 1 }
        // A letter with an accent is another one than the same letter without.
        before = min(old.startOfLetter(at: before), new.startOfLetter(at: before))
        while after > 0, old.startOfLetter(at: a.count - after) < a.count - after
                || new.startOfLetter(at: b.count - after) < b.count - after {
            after -= 1
        }
        // Nor is a letter the same in Arabic when others come next to it that weren't there. It's joined to them and looks
        // different.
        func isJoined(_ letters: [unichar], at place: Int) -> Bool {
            (1..<max(1, letters.count)).contains(place) && letters[place - 1].isInArabicScript && letters[place].isInArabicScript
        }
        if before < max(a.count, b.count), isJoined(a, at: before) || isJoined(b, at: before) {
            before = old.startOfLetter(at: before - 1)
        }
        if after > 0, isJoined(a, at: a.count - after) || isJoined(b, at: b.count - after) {
            after -= old.rangeOfComposedCharacterSequence(at: a.count - after).length
        }
        (self.before, self.after, self.old, self.new) = (before, after, a.count, b.count)
    }

    /// How many characters there are in both.
    var kept: Int { before + after }

    /// Where a character of the new text was in the old one, and how many go on from there as they did. `nil` if it wasn't there.
    func origin(of place: Int) -> (place: Int, count: Int)? {
        if place < before { return (place, before - place) }
        return place >= new - after && place < new ? (place - new + old, new - place) : nil
    }

    /// Where a part of the new text was in the old one, or `nil` if not all of it was there in one piece.
    func origin(of range: NSRange) -> NSRange? {
        guard let start = origin(of: range.location), start.count >= range.length else { return nil }
        return NSRange(location: start.place, length: range.length)
    }
}

private extension NSString {
    var characters: [unichar] {
        [unichar](unsafeUninitializedCapacity: length) { buffer, count in
            if length > 0 { getCharacters(buffer.baseAddress!, range: NSRange(location: 0, length: length)) }
            count = length
        }
    }

    /// Where the letter starts that's at a place, with all that's written above and below it.
    func startOfLetter(at place: Int) -> Int { place < length ? rangeOfComposedCharacterSequence(at: place).location : length }
}
