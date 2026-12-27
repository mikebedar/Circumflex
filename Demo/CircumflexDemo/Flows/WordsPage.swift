import AVFoundation
import Circumflex
import SwiftUI

/// A poem by Edward Lear that's read to you, with every word lighting up as it's said. The app draws the words. Where they are is
/// up to the flow. On a wide screen the three verses are side by side, under the moon.
struct WordsPage: View {
    @State private var reader = Reader()
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size, isWide = size.width > 1.25 * size.height
            // A box in which no line of the verses is too long for its column once the type is as large as it can be.
            let height = isWide ? size.width / 3.8 : size.height
            // It's only drawn again and again for as long as something is being said.
            TimelineView(.animation(paused: !reader.isReading)) { timeline in
                TextFlow(isWide ? Self.versesInARow : Self.poem) {
                    TextFlowFrame(columns: isWide ? 3 : 1, gutter: isSmall ? 20 : 36)
                        .frame(height: height)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                    Image(uiImage: Moon.image)
                        .resizable()
                        .scaledToFit()
                        .frame(width: isWide ? 0.8 * (size.height - height) : isSmall ? 96 : 230)
                        .textFlowsAround(Circle(), outset: 12, side: .left)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .accessibilityHidden(true)
                }
                .scalesText(0.3...1.6)
                .drawsWords { word, context in
                    let light = reader.light(on: word.range, at: timeline.date)
                    context.opacity = 0.32 + 0.68 * light.isSaid
                    if light.isBeingSaid > 0 {
                        let glow = Color(red: 1, green: 0.8, blue: 0.4).opacity(light.isBeingSaid)
                        context.addFilter(.shadow(color: glow, radius: 9))
                    }
                    word.draw(in: &context)
                }
            }
        }
        .padding(isSmall ? 20 : 56)
        .background(Color(red: 0.035, green: 0.05, blue: 0.11), ignoresSafeAreaEdges: .all)
        .environment(\.colorScheme, .dark)
        .toolbarColorScheme(.dark, for: .navigationBar)
        // Only this turns the clock white, where there's nothing but this page on the screen.
        .preferredColorScheme(sizeClass == .compact ? .dark : nil)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(reader.isReading ? "Stop" : "Read Aloud", systemImage: reader.isReading ? "stop.fill" : "play.fill") {
                    if reader.isReading { reader.stop() } else { reader.read(String(Self.poem.characters)) }
                }
                .accessibilityIdentifier("read")
            }
        }
        .onDisappear { reader.stop() }
    }

    private var isSmall: Bool { sizeClass == .compact || verticalSizeClass == .compact }

    private static let poem = typeset(spaceAboveVerses: 16)
    /// The same words. Each verse has as much space above it as the title takes up, so that they all start at the same height.
    private static let versesInARow = typeset(spaceAboveVerses: 52)

    /// Lines that rhyme with the one before them are set further in.
    private static func typeset(spaceAboveVerses: CGFloat) -> AttributedString {
        let color = UIColor(red: 0.96, green: 0.95, blue: 0.90, alpha: 1)
        let title = NSAttributedString.styled(
            "The Owl and the Pussy-Cat\n", Typeface.italic(30), leading: 38, color: color, spaceAfter: 14)
        var indentsNext = false
        let lines = words.split(separator: "\n", omittingEmptySubsequences: false).map { line in
            defer { indentsNext = !line.isEmpty && !indentsNext }
            return NSAttributedString.styled(
                line + "\n", Typeface.serif(20), leading: line.isEmpty ? spaceAboveVerses : 26, color: color,
                indent: line.count < 12 ? 84 : indentsNext ? 20 : 0)
        }
        return AttributedString(lines.reduce(title) { $0 + $1 })
    }

    private static let words = """
        The Owl and the Pussy-Cat went to sea
        In a beautiful pea-green boat,
        They took some honey, and plenty of money
        Wrapped up in a five-pound note.
        The Owl looked up to the stars above,
        And sang to a small guitar,
        “O lovely Pussy! O Pussy, my love,
        What a beautiful Pussy you are,
        You are,
        You are!
        What a beautiful Pussy you are!”

        Pussy said to the Owl, “You elegant fowl!
        How charmingly sweet you sing!
        O let us be married! too long we have tarried:
        But what shall we do for a ring?”
        They sailed away, for a year and a day,
        To the land where the Bong-tree grows
        And there in a wood a Piggy-wig stood
        With a ring at the end of his nose,
        His nose,
        His nose,
        With a ring at the end of his nose.

        “Dear pig, are you willing to sell for one shilling
        Your ring?” Said the Piggy, “I will.”
        So they took it away, and were married next day
        By the Turkey who lives on the hill.
        They dinèd on mince, and slices of quince,
        Which they ate with a runcible spoon;
        And hand in hand, on the edge of the sand,
        They danced by the light of the moon,
        The moon,
        The moon,
        They danced by the light of the moon.
        """
}

/// Reads a text aloud, and knows which words it has said.
@Observable private final class Reader {
    private(set) var isReading = false
    /// The words that have been said so far, and when.
    @ObservationIgnored private var said: [(range: NSRange, time: Date)] = []
    @ObservationIgnored private let voice = AVSpeechSynthesizer()
    @ObservationIgnored private lazy var listener = Listener { [weak self] in self?.hear($0) }

    func read(_ text: String) {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-GB")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.86
        // Nobody has to hear it in a test.
        utterance.volume = LaunchOptions.animates ? 1 : 0
        voice.delegate = listener
        (said, isReading) = ([], true)
        voice.speak(utterance)
    }

    func stop() {
        voice.stopSpeaking(at: .immediate)
        isReading = false
    }

    /// How far a word has lit up since it was said, and how much of its glow is left, both from 0 to 1.
    func light(on range: NSRange, at time: Date) -> (isSaid: Double, isBeingSaid: Double) {
        guard isReading else { return (1, 0) }
        guard let word = said.last(where: { NSIntersectionRange($0.range, range).length > 0 }) else {
            // It says some of them in one go, and tells of the first one only.
            return (range.location < said.last?.range.location ?? 0 ? 1 : 0, 0)
        }
        let age = time.timeIntervalSince(word.time)
        return (min(1, max(0, age / 0.15)), max(0, 1 - age / 0.9))
    }

    /// Takes the next word, or `nil` once there are no more.
    private func hear(_ word: NSRange?) {
        if let word { said.append((word, .now)) } else { isReading = false }
    }
}

/// Passes on what the voice is about to say. It can be told on any thread.
nonisolated private final class Listener: NSObject, AVSpeechSynthesizerDelegate {
    private let hears: @MainActor @Sendable (NSRange?) -> Void

    init(hears: @escaping @MainActor @Sendable (NSRange?) -> Void) { self.hears = hears }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, willSpeakRangeOfSpeechString range: NSRange,
                           utterance: AVSpeechUtterance) {
        Task { @MainActor [hears] in hears(range) }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor [hears] in hears(nil) }
    }
}
