import CoreGraphics

/// Punctuation that hangs outside the edge of a column.
///
/// A line that ends in a period looks shorter than one that ends in a letter, because there's hardly any ink there. If the
/// period is outside, the letters line up and the edge looks straight.
enum HangingPunctuation {
    /// How much of a character's width hangs: all of it when it's small, some when it's larger, and none for anything else.
    static func share(of character: UInt16) -> CGFloat {
        switch character {
        case 0x2E, 0x2C, 0x27, 0x22, 0x2018...0x201F, // . , ' " and curly quotes
             0x2D, 0x2010, 0x2011, 0x05BE, // hyphens, and the Hebrew one
             0x05F3, 0x05F4, 0x060C, 0x06D4, // Hebrew quotes, the Arabic comma and the Urdu period
             0x3001, 0x3002, 0xFF0C, 0xFF0E: 1 // Chinese and Japanese commas and periods
        case 0x3A, 0x3B, 0x061B, 0x2013, 0x2039, 0x203A: 0.5 // : ; – ‹ › and the Arabic semicolon
        case 0x2014, 0x2015, 0x2026, 0xAB, 0xBB: 0.35 // — … « »
        default: 0
        }
    }
}
