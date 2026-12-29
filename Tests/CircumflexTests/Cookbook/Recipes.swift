import AVFoundation
import Circumflex
import SwiftUI

// The code of `Docs/Cookbook.md`, as it stands there. `CookbookTests` draws the document's pictures with it, and makes sure that
// the two are the same. An app could write all of it, so nothing here is `@testable`.

// MARK: - A first flow

extension Cookbook {
    struct FirstFlow: View {
        let story = """
            Time is but the stream I go a-fishing in. I drink at it; but while I drink I see the sandy \
            bottom and detect how shallow it is. Its thin current slides away, but eternity remains. I \
            would drink deeper; fish in the sky, whose bottom is pebbly with stars.
            """

        var body: some View {
            // 1. A flow has a text, and a frame is where the text goes.
            TextFlow(story) {
                ZStack(alignment: .trailing) {
                    TextFlowFrame()

                    // 2. You can put any other view there as well …
                    Circle()
                        .fill(.orange)
                        .frame(width: 72, height: 72)
                        // 3. … and have the text go around it.
                        .textFlowsAround(Circle())
                }
            }
            // Only as tall as its text
            .fixedSize(horizontal: false, vertical: true)
            .padding()
        }
    }
}

// MARK: - The text

extension Cookbook {
    struct Greeting: View {
        var body: some View {
            TextFlow(text) {
                TextFlowFrame()
            }
        }

        private var text: AttributedString {
            var text = AttributedString("Good morning")
            text.font = .largeTitle.bold()
            text.foregroundColor = .red
            return text
        }
    }

    static var ownFont: AttributedString {
        var text = AttributedString("Good morning")
        text.uiKit.font = UIFont(name: "Baskerville-Italic", size: 36)
        text.foregroundColor = .indigo
        return text
    }

    static var coloredWords: AttributedString {
        var text = AttributedString("""
            Pick a pear while it’s hard, because a pear ripens from the inside out. Press it just below \
            the stem. If it gives a little, the pear is ready.
            """)
        text.uiKit.font = UIFont(name: "Baskerville", size: 26)

        // One place in the text
        if let range = text.range(of: "from the inside out") {
            text[range].foregroundColor = .red
        }

        // Every place where it says “pear”
        for range in text.characters.ranges(of: "pear") {
            text[range].backgroundColor = .yellow
        }
        return text
    }

    static var markdown: AttributedString {
        var text = AttributedString(localized: """
            Press the pear **just below the stem**, and *very* gently. ~~Squeeze its belly.~~

            Is it hard? Put it next to a banana for a day.
            """)
        text.uiKit.font = UIFont(name: "Baskerville", size: 26)
        return text
    }

    static var withHeadline: AttributedString {
        var headline = AttributedString("How to Ripen a Pear\n")
        headline.uiKit.font = UIFont(name: "Baskerville-SemiBold", size: 30)
        headline.foregroundColor = .red

        // A little space under it
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 6
        headline.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

        var article = AttributedString("""
            Pick it while it’s hard, and leave it on the table for a few days. In a paper bag with a \
            banana it takes half as long. Then press it just below the stem.
            """)
        article.uiKit.font = UIFont(name: "Baskerville", size: 20)

        let text = headline + article
        return text
    }

    static func acrossTheColumns(_ article: AttributedString) -> some View {
        TextFlow(article) {
            VStack(alignment: .leading, spacing: 12) {
                Text("How to Ripen a Pear")
                    .font(.title.bold())
                TextFlowFrame(columns: 2)
            }
        }
    }

    static func bookText(_ words: String, indent: CGFloat = 0) -> AttributedString {
        let style = NSMutableParagraphStyle()
        style.alignment = .justified
        style.lineSpacing = 3
        style.firstLineHeadIndent = indent

        var text = AttributedString(words)
        text.uiKit.font = UIFont(name: "Baskerville", size: 16)
        text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

        // How its lines break. The next group of recipes is about that.
        text.textWrapping = TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)
        return text
    }

    static func list(_ items: [String]) -> AttributedString {
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 6
        // The words start 22 points from the edge, after the bullet and on every line below it.
        style.tabStops = [NSTextTab(textAlignment: .natural, location: 22)]
        style.headIndent = 22

        var text = AttributedString(items.map { "•\t" + $0 }.joined(separator: "\n"))
        text.uiKit.font = UIFont(name: "Baskerville", size: 20)
        text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))
        return text
    }

    static var bullets: some View {
        TextFlow(list([
            "Pick it while it’s hard.",
            "Leave it on the table for a few days. In a paper bag with a banana it takes half as long.",
            "Press it just below the stem. If it gives a little, it’s ready.",
        ])) {
            TextFlowFrame()
        }
    }

    static func text(fromMarkdown markdown: String) -> AttributedString {
        var text = AttributedString()
        for line in markdown.split(separator: "\n") {
            var words = String(line)
            var font = UIFont(name: "Baskerville", size: 18)
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = 8

            if words.hasPrefix("## ") {
                // A heading
                words.removeFirst(3)
                font = UIFont(name: "Baskerville-SemiBold", size: 26)
            } else if words.hasPrefix("- ") {
                // An item of a list
                words = "•\t" + words.dropFirst(2)
                style.tabStops = [NSTextTab(textAlignment: .natural, location: 20)]
                style.headIndent = 20
            }

            var paragraph = boldAndItalic(words)
            paragraph.uiKit.font = font
            paragraph.mergeAttributes(AttributeContainer([.paragraphStyle: style]))

            if !text.characters.isEmpty { text += "\n" }
            text += paragraph
        }
        return text
    }

    /// Reads the asterisks in a line. If it can't, the line stays as it is.
    static func boldAndItalic(_ words: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible
        )
        let text = try? AttributedString(markdown: words, options: options)
        return text ?? AttributedString(words)
    }

    static var plainText: some View {
        TextFlow("Pears ripen from the inside out. Press the neck. If it gives a little, it’s ready.") {
            TextFlowFrame()
        }
        .font(.body)
        .lineSpacing(4)
    }

    struct ScaledText: View {
        @ScaledMetric(relativeTo: .body) private var size: CGFloat = 18

        var body: some View {
            TextFlow(text) {
                TextFlowFrame()
            }
        }

        private var text: AttributedString {
            var text = AttributedString("Pears ripen from the inside out.")
            text.uiKit.font = UIFont(name: "Baskerville", size: size)
            return text
        }
    }

    static var withSymbol: AttributedString {
        let font = UIFont(name: "Baskerville", size: 26)!
        let size = UIImage.SymbolConfiguration(font: font)
        let heart = UIImage(systemName: "heart.fill", withConfiguration: size)!
        let attachment = NSTextAttachment(image: heart.withTintColor(.systemRed))

        var text = AttributedString("Tap ")
        text += AttributedString(NSAttributedString(attachment: attachment))
        text += AttributedString(" to find a recipe again.")
        text.uiKit.font = font
        return text
    }
}

// MARK: - TextWrapping

extension Cookbook {
    static var balanced: some View {
        TextFlow(headline, wrapping: .balanced) {
            TextFlowFrame()
        }
    }

    static var asInABook: some View {
        TextFlow(paragraph, wrapping: TextWrapping(.optimal, hyphenates: true, hangsPunctuation: true)) {
            TextFlowFrame()
        }
    }

    static var eachInItsOwnWay: AttributedString {
        var title = headline
        title.textWrapping = .balanced

        var article = shortStory
        article.textWrapping = TextWrapping(.optimal, hyphenates: true)

        let text = title + "\n" + article
        return text
    }

    static var pi: some View {
        TextFlow(digits, wrapping: .character) {
            TextFlowFrame(shape: Circle())
        }
    }
}

// MARK: - TextFlow: frames and columns

extension Cookbook {
    static var columns: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 3, gutter: 24)
        }
    }

    struct Columns: View {
        @Environment(\.horizontalSizeClass) private var sizeClass

        var body: some View {
            TextFlow(story) {
                TextFlowFrame(columns: sizeClass == .compact ? 1 : 3, gutter: 24)
            }
        }
    }

    static var frames: some View {
        TextFlow(story) {
            HStack(spacing: 24) {
                // The text starts here …
                TextFlowFrame()
                    .frame(width: 190)

                VStack(spacing: 16) {
                    Image(uiImage: hills)
                        .resizable()
                        .scaledToFill()
                        // 140 points high, and no wider than there's room
                        .frame(minWidth: 0, maxHeight: 140)
                        .clipped()

                    // … and goes on here.
                    TextFlowFrame(columns: 2, gutter: 24)
                }
            }
        }
    }

    static var numberedFrames: some View {
        TextFlow(story) {
            HStack(spacing: 24) {
                TextFlowFrame(order: 2)
                TextFlowFrame(order: 1)
            }
        }
    }

    static var shapes: some View {
        TextFlow(story) {
            HStack(spacing: 16) {
                ForEach(0..<3) { _ in
                    TextFlowFrame(shape: Circle().inset(by: 12))
                        .background(sand, in: .circle)
                }
            }
        }
    }

    struct Recap: View {
        let text: AttributedString

        var body: some View {
            TextFlow(text) {
                TextFlowFrame(shape: Circle().inset(by: 16))
            }
            // From half as large as it's written to four times as large
            .scalesText(0.5...4)
            .background(clay, in: .circle)
        }
    }

    struct Welcome: View {
        var body: some View {
            TextFlow(title, wrapping: .balanced) {
                TextFlowFrame()
            }
            .multilineTextAlignment(.center)
            // Only as tall as its lines, so that it can be in the middle
            .fixedSize(horizontal: false, vertical: true)
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background {
                Image(uiImage: hills)
                    .resizable()
                    .scaledToFill()
                    // Darker, so that white letters stand out everywhere
                    .overlay(.black.opacity(0.4))
                    .ignoresSafeArea()
            }
        }

        private var title: AttributedString {
            var title = AttributedString("Every trail within an hour of home")
            title.uiKit.font = UIFont(name: "Baskerville-SemiBold", size: 48)
            title.foregroundColor = .white
            return title
        }
    }

    static var scrolling: some View {
        ScrollView {
            TextFlow(shortStory) {
                VStack(spacing: 14) {
                    Text("The Stream")
                        .font(.custom("Baskerville", size: 30))
                    TextFlowFrame(columns: 2, gutter: 28)
                    Text("Henry David Thoreau, 1854")
                        .font(.custom("Baskerville-Italic", size: 16))
                }
            }
            .padding(.horizontal)
        }
    }

    struct ReadMore: View {
        @State private var isOpen = false
        @State private var hasMore = false

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                TextFlow(story) {
                    TextFlowFrame(columns: 2, gutter: 28)
                }
                .onFlowChange { flow in
                    // Text is overset when there's more of it than fits.
                    hasMore = flow.isOverset
                }
                // Room for five lines at first, and then for all of them
                .frame(height: isOpen ? nil : 110)

                if hasMore {
                    Button("Read more") { isOpen = true }
                }
            }
        }
    }
}

// MARK: - TextFlow: around pictures and other views

extension Cookbook {
    static var picture: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
            Image(uiImage: pear)
                .resizable()
                .scaledToFit()
                .frame(height: 280)
                .textFlowsAround(outlineOf: pear, outset: 14)
        }
    }

    static var pictureOnWhite: some View {
        Image(uiImage: pearOnWhite)
            .resizable()
            .scaledToFit()
            .textFlowsAround(outlineOf: pearOnWhite, tracing: .nonWhiteAreas(), outset: 14)
    }

    struct DraggedPear: View {
        @State var place = CGSize.zero
        @GestureState private var drag = CGSize.zero

        var body: some View {
            TextFlow(story) {
                TextFlowFrame()
                Image(uiImage: pear)
                    .resizable()
                    .scaledToFit()
                    .frame(height: 180)
                    .textFlowsAround(outlineOf: pear, side: .largest)
                    // Whatever moves the picture comes after textFlowsAround.
                    .offset(x: place.width + drag.width, y: place.height + drag.height)
                    .gesture(
                        DragGesture()
                            .updating($drag) { value, drag, _ in
                                drag = value.translation
                            }
                            .onEnded { value in
                                place.width += value.translation.width
                                place.height += value.translation.height
                            }
                    )
            }
        }
    }

    static var portrait: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
            Image(uiImage: hills)
                .resizable()
                .scaledToFill()
                .frame(width: 190, height: 190)
                .clipShape(.circle)
                .textFlowsAround(Circle(), outset: 14)
        }
    }

    static var figure: some View {
        TextFlow(story) {
            ZStack(alignment: .topTrailing) {
                TextFlowFrame()

                VStack(alignment: .leading, spacing: 6) {
                    Image(uiImage: hills)
                        .resizable()
                        .scaledToFit()
                    Text("The hills behind the pond, early in the morning")
                        .font(.custom("Baskerville-Italic", size: 15))
                }
                .frame(width: 270)
                .textFlowsAround(outset: Edges(left: 24, bottom: 10))
            }
        }
    }

    static var oneSide: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .frame(height: 230)
                .textFlowsAround(outlineOf: balloon, side: .right)
                .offset(x: -60)
        }
    }

    static var quote: some View {
        TextFlow(story) {
            TextFlowFrame(columns: 2, gutter: 28)
            Text("Our life is frittered away by detail.")
                .font(.custom("Baskerville-Italic", size: 34))
                .foregroundStyle(clay)
                .multilineTextAlignment(.center)
                .frame(width: 250)
                .textFlowsAround(.lines, outset: 14)
        }
    }

    static var balancedQuote: some View {
        TextFlow(quotation, wrapping: .balanced) {
            TextFlowFrame()
        }
        .frame(width: 250)
        .fixedSize(horizontal: false, vertical: true)
        .textFlowsAround(.lines, outset: 14)
    }

    struct DropCap: View {
        var body: some View {
            TextFlow(rest) {
                ZStack(alignment: .topLeading) {
                    TextFlowFrame(columns: 2, gutter: 28)
                    Text(String(story.characters.prefix(1)))
                        .font(.custom("Baskerville", size: 52))
                        .foregroundStyle(.white)
                        // As tall as three lines
                        .frame(width: 58, height: 58)
                        .background(clay)
                        .textFlowsAround(outset: Edges(right: 8))
                }
            }
            // VoiceOver reads all of the text, and not a letter and then the rest.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(story))
        }

        /// The text without its first letter
        private var rest: AttributedString {
            var rest = story
            rest.characters.removeFirst()
            // After a word of only one letter, like “I”, there's a space.
            if rest.characters.first == " " { rest.characters.removeFirst() }
            return rest
        }
    }

    static var skipped: some View {
        TextFlow(story) {
            ZStack(alignment: .leading) {
                TextFlowFrame(columns: 2)
                Image(uiImage: hills)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 110)
                    .textFlowsAround(behavior: .jumpOver)
                    .offset(x: 20)
            }
        }
    }

    static var narrowGaps: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .frame(height: 200)
                .textFlowsAround(outlineOf: balloon, minimumTextWidth: 120)
                .offset(x: 50)
        }
    }

    static var ring: some View {
        TextFlow(story) {
            let ring = Circle().inset(by: 4).stroke(lineWidth: 8)

            TextFlowFrame()
            ring
                .fill(clay)
                .frame(width: 230, height: 230)
                .textFlowsAround(ring, ignoresHoles: false)
        }
    }

    static var inside: some View {
        TextFlow(story) {
            TextFlowFrame()
            Image(uiImage: balloon)
                .resizable()
                .scaledToFit()
                .opacity(0.3)
                .textFlowsAround(outlineOf: balloon, isInverted: true, minimumTextWidth: 90)
        }
    }

    static var twoStories: some View {
        TextFlow(story) {
            HStack(spacing: 28) {
                // For the story of the outer flow
                TextFlowFrame()

                // Another flow, with a story of its own
                TextFlow(secondStory) {
                    ZStack(alignment: .leading) {
                        TextFlowFrame()
                        Image(uiImage: pear)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 154, height: 220)
                            .textFlowsAround(outlineOf: pear, outset: 14)
                            // Left by half of its width and half of the spacing: exactly between the two
                            .offset(x: -77 - 14)
                    }
                }
            }
        }
    }
}

// MARK: - TextFlow: movement and change

extension Cookbook {
    struct Sunrise: View {
        @State var y: CGFloat = 90

        var body: some View {
            TextFlow(poem) {
                ZStack(alignment: .leading) {
                    TextFlowFrame()
                    Circle()
                        .fill(clay)
                        .frame(width: 70, height: 70)
                        .textFlowsAround(Circle(), side: .right, behavior: .slideAside)
                        .offset(x: -12, y: y)
                }
            }
            // As tall as the poem, so that the sun goes by all of its lines
            .fixedSize(horizontal: false, vertical: true)
            .onTapGesture {
                withAnimation(.smooth(duration: 3)) { y = -y }
            }
        }
    }

    struct Opening: View {
        @State var isOpen = false

        var body: some View {
            TextFlow(story) {
                TextFlowFrame()
                Image(uiImage: hills)
                    .resizable()
                    .scaledToFill()
                    .frame(height: isOpen ? 110 : 0)
                    .clipped()
                    .textFlowsAround(outset: isOpen ? 12 : 0, behavior: .makeRoom)
            }
            .onTapGesture {
                withAnimation { isOpen.toggle() }
            }
        }
    }

    struct Answer: View {
        /// As much of the answer as there is so far
        let text: AttributedString

        var body: some View {
            TextFlow(text) {
                TextFlowFrame()
            }
            .animatesChanges()
        }
    }

    struct Chat: View {
        let pieces: AsyncStream<String>
        /// All that has come in so far, just as it came
        @State private var answer = ""

        var body: some View {
            ScrollView {
                Answer(text: text(fromMarkdown: answer))
                    .padding()
            }
            .task {
                for await piece in pieces { answer += piece }
            }
        }
    }
}

// MARK: - TextFlow: words and lines

extension Cookbook {
    struct ReadAloud: View {
        let text: AttributedString
        /// Where the word is that's being said
        let spoken: NSRange

        var body: some View {
            TextFlow(text) {
                TextFlowFrame()
            }
            .drawsWords { word, context in
                let isSaid = word.range.location <= spoken.location
                context.opacity = isSaid ? 1 : 0.3
                word.draw(in: &context)
            }
        }
    }

    @MainActor @Observable final class Reader: NSObject, AVSpeechSynthesizerDelegate {
        /// Until it starts to read, all of the text counts as said, and nothing is faint.
        private(set) var spoken = NSRange(location: NSNotFound, length: 0)
        private let synthesizer = AVSpeechSynthesizer()

        func read(_ text: AttributedString) {
            synthesizer.delegate = self
            synthesizer.speak(AVSpeechUtterance(string: String(text.characters)))
        }

        nonisolated func speechSynthesizer(
            _ synthesizer: AVSpeechSynthesizer,
            willSpeakRangeOfSpeechString range: NSRange,
            utterance: AVSpeechUtterance
        ) {
            Task { @MainActor in spoken = range }
        }
    }

    struct PoemReader: View {
        @State private var reader = Reader()

        var body: some View {
            ReadAloud(text: poem, spoken: reader.spoken)
                .onTapGesture { reader.read(poem) }
        }
    }

    struct Found: View {
        let search: String

        var body: some View {
            TextFlow(story) {
                TextFlowFrame(columns: 2, gutter: 28)
            }
            .drawsWords { word, context in
                // What's drawn first is behind the word.
                if word.text.localizedStandardContains(search) {
                    let box = Path(roundedRect: word.rect.insetBy(dx: -3, dy: 0), cornerRadius: 5)
                    context.fill(box, with: .color(ochre.opacity(0.5)))
                }
                word.draw(in: &context)
            }
        }
    }

    struct WordCloud: View {
        let harvest: [(name: String, amount: CGFloat)]

        var body: some View {
            TextFlow(text) {
                TextFlowFrame()
                Image(uiImage: pear)
                    .resizable()
                    .scaledToFit()
                    .opacity(0.15)
                    .textFlowsAround(outlineOf: pear, outset: 6, isInverted: true)
            }
            // Makes everything as large as fits, and keeps the words in proportion.
            .scalesText(0.2...4)
        }

        /// The more there is of something, the larger it's written.
        private var text: AttributedString {
            let colors = [clay, sea, night, ochre]
            var text = AttributedString()
            for (index, fruit) in harvest.enumerated() {
                var word = AttributedString(fruit.name.uppercased() + " ")
                word.uiKit.font = UIFont(name: "AvenirNextCondensed-Heavy", size: 8 + fruit.amount / 3)
                word.foregroundColor = colors[index % colors.count]
                text += word
            }

            // In the middle, with the lines close together
            let style = NSMutableParagraphStyle()
            style.alignment = .center
            style.lineHeightMultiple = 0.78
            text.mergeAttributes(AttributeContainer([.paragraphStyle: style]))
            return text
        }
    }

    struct Numbered: View {
        @State private var lines: [LineFlow] = []

        var body: some View {
            TextFlow(story) {
                TextFlowFrame()
            }
            .onFlowChange { lines = $0.lines }
            .overlay(alignment: .topLeading) {
                ForEach(lines.indices, id: \.self) { index in
                    if (index + 1).isMultiple(of: 5) {
                        Text("\(index + 1)")
                            .font(.custom("Baskerville-Italic", size: 16))
                            .position(x: -24, y: lines[index].rect.midY)
                    }
                }
            }
            // Room for the numbers
            .padding(.leading, 40)
        }
    }
}

// MARK: - PageLayout

extension Cookbook {
    static let page = PageLayout(
        size: CGSize(width: 720, height: 386),
        items: [
            .text(id: "title", frame: CGRect(x: 28, y: 28, width: 664, height: 40)),
            .text(id: "left", frame: CGRect(x: 28, y: 82, width: 430, height: 276),
                  columns: 2, gutter: 24),
            .text(id: "right", frame: CGRect(x: 482, y: 82, width: 210, height: 276)),
            .picture(id: "pear", image: pear, frame: CGRect(x: 392, y: 94, width: 156, height: 223),
                     clippingPath: .alphaChannel()),
        ],
        stories: [
            PageStory(id: "title", text: title, frames: ["title"]),
            // This one starts in "left" and goes on in "right".
            PageStory(id: "story", text: story, frames: ["left", "right"]),
        ]
    )

    struct Leaflet: View {
        let page: PageLayout

        var body: some View {
            LayoutCanvas(page: .constant(page))
                // Blue lines around everything. Leave this out for a page without them.
                .guides(.frames)
                // Nobody can move anything.
                .disabled(true)
                // The canvas has no paper of its own.
                .background(paper)
        }
    }

    static var changed: PageLayout {
        var page = page

        // The pear goes to the left and leans over.
        page["pear"]?.frame.origin.x = 175
        page["pear"]?.rotation = .degrees(20)

        // The last column becomes an ellipse.
        page["right"]?.textFrame?.shape = .ellipse
        return page
    }

    static func changeMore(of page: inout PageLayout) {
        // Another picture in the same place
        page["pear"]?.picture?.image = balloon

        // Something new, in front of everything else
        let corner = CGRect(x: 28, y: 258, width: 150, height: 100)
        page.items.append(.picture(id: "hills", image: hills, frame: corner))

        // Another text in the same frames
        page[story: "story"] = PageStory(id: "story", text: shortStory, frames: ["left", "right"])

        // Take something off the page.
        page.remove("title")
    }

    struct Editor: View {
        @State var page: PageLayout
        /// The id of what's selected
        @State var selection: PageItem.ID?

        var body: some View {
            VStack(spacing: 0) {
                LayoutCanvas(page: $page, selection: $selection)
                    .guides(.frames)
                    // Room for the handles
                    .padding(24)

                Button("Delete") {
                    if let selection { page.remove(selection) }
                    selection = nil
                }
                .disabled(selection == nil)
            }
            .background(paper)
        }
    }

    struct CardEditor: View {
        @State var page = PageLayout(
            size: CGSize(width: 300, height: 200),
            items: [.text(id: "greeting", frame: CGRect(x: 16, y: 14, width: 170, height: 90))]
        )
        @State var greeting = "Happy birthday"
        @State var color = Color.black

        var body: some View {
            VStack(spacing: 16) {
                LayoutCanvas(page: $page)
                    .aspectRatio(page.size, contentMode: .fit)
                    // Behind the canvas, where nobody can move it
                    .background { Image(uiImage: hills).resizable() }
                TextField("Greeting", text: $greeting)
                ColorPicker("Color", selection: $color)
            }
            .padding()
            .onChange(of: greeting, initial: true) { write() }
            .onChange(of: color) { write() }
        }

        /// Puts the greeting on the page, in its color.
        private func write() {
            var text = AttributedString(greeting)
            text.uiKit.font = UIFont(name: "Baskerville-SemiBold", size: 32)
            text.foregroundColor = color
            page[story: "greeting"] = PageStory(
                id: "greeting",
                text: text,
                frames: ["greeting"],
                // Smaller type if there's more to say than fits
                scaling: 0.3...1
            )
        }
    }

    struct Arrangement: Codable {
        struct Place: Codable {
            var frame: CGRect
            var degrees: Double
        }

        /// Where each item is
        var places: [PageItem.ID: Place] = [:]
        /// Which frames each story goes through
        var frames: [PageStory.ID: [PageItem.ID]] = [:]

        init(of page: PageLayout) {
            for item in page.items {
                places[item.id] = Place(frame: item.frame, degrees: item.rotation.degrees)
            }
            for story in page.stories {
                frames[story.id] = story.frames
            }
        }

        func apply(to page: inout PageLayout) {
            for item in page.items {
                if let place = places[item.id] {
                    page[item.id]?.frame = place.frame
                    page[item.id]?.rotation = .degrees(place.degrees)
                } else {
                    // Someone has deleted it.
                    page.remove(item.id)
                }
            }
            for (story, frames) in frames {
                page[story: story]?.frames = frames
            }
        }
    }

    static func save(_ page: PageLayout, to file: URL) throws {
        let data = try JSONEncoder().encode(Arrangement(of: page))
        try data.write(to: file)
    }

    static func restore(_ page: inout PageLayout, from file: URL) throws {
        let data = try Data(contentsOf: file)
        try JSONDecoder().decode(Arrangement.self, from: data).apply(to: &page)
    }

    struct SavedPage: View {
        let file: URL
        @State var page: PageLayout
        @Environment(\.scenePhase) private var scenePhase

        var body: some View {
            LayoutCanvas(page: $page)
                .background(paper)
                .onAppear {
                    // There's no file the first time.
                    try? restore(&page, from: file)
                }
                .onChange(of: scenePhase) {
                    if scenePhase == .background { try? save(page, to: file) }
                }
        }
    }

    static var cutOuts: PageLayout {
        let page = PageLayout(
            size: CGSize(width: 664, height: 330),
            items: [
                .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330),
                      columns: 2, gutter: 28),

                // All of the picture
                .picture(image: hills, frame: CGRect(x: 0, y: 5, width: 150, height: 100)),

                // An ellipse
                .picture(image: hills, frame: CGRect(x: 514, y: 5, width: 150, height: 110),
                         clippingPath: .ellipse),

                // Everything that isn't transparent
                .picture(image: pear, frame: CGRect(x: 262, y: 88, width: 140, height: 200),
                         clippingPath: .alphaChannel()),

                // A shape of your own, with text only on the side where there's more room
                .picture(image: hills, frame: CGRect(x: 0, y: 166, width: 164, height: 164), scaling: .fill,
                         clippingPath: .path(star), runaround: Runaround(.clippingPath, side: .largest)),
            ],
            stories: [PageStory(text: story, frames: ["story"])]
        )
        return page
    }

    struct Star: Shape {
        nonisolated func path(in rect: CGRect) -> Path {
            // Ten corners around the center, by turns far from it and close to it
            let corners = (0..<10).map { corner in
                let angle = Angle.degrees(Double(corner) * 36 - 90).radians
                let reach = corner.isMultiple(of: 2) ? 0.5 : 0.24
                return CGPoint(x: rect.midX + cos(angle) * reach * rect.width,
                               y: rect.midY + sin(angle) * reach * rect.height)
            }
            var path = Path()
            path.addLines(corners)
            path.closeSubpath()
            return path
        }
    }

    static var star: UnitPath {
        let picture = CGRect(x: 0, y: 0, width: 900, height: 600)
        let middle = CGRect(x: 150, y: 0, width: 600, height: 600)
        let star = UnitPath(Star().path(in: middle).cgPath, in: picture)
        return star
    }

    static let turned = PageLayout(
        size: CGSize(width: 664, height: 330),
        items: [
            .text(id: "story", frame: CGRect(x: 0, y: 0, width: 664, height: 330),
                  columns: 2, gutter: 28),
            .text(id: "quote", frame: CGRect(x: 178, y: 95, width: 300, height: 110),
                  rotation: .degrees(-12), runaround: Runaround(.lines, outset: 14)),
        ],
        stories: [
            PageStory(text: story, frames: ["story"]),
            PageStory(text: quotation, frames: ["quote"], wrapping: .balanced),
        ]
    )

    static let cover = PageLayout(
        size: CGSize(width: 664, height: 330),
        items: [
            // From back to front: first the picture, then the title on top of it
            .picture(image: hills, frame: CGRect(x: 0, y: 0, width: 664, height: 330), scaling: .fill),
            .text(id: "title", frame: CGRect(x: 24, y: 24, width: 380, height: 140)),
        ],
        stories: [
            PageStory(text: headline, frames: ["title"], wrapping: .balanced),
        ]
    )

    static let chain = PageLayout(
        size: CGSize(width: 664, height: 360),
        items: [
            .text(id: "a", frame: CGRect(x: 0, y: 0, width: 200, height: 360)),
            .text(id: "b", frame: CGRect(x: 232, y: 0, width: 200, height: 140)),
            .text(id: "c", frame: CGRect(x: 464, y: 0, width: 200, height: 200),
                  insets: 10, shape: .ellipse),
            .text(id: "d", frame: CGRect(x: 232, y: 230, width: 432, height: 130),
                  columns: 2, gutter: 32),
        ],
        stories: [
            PageStory(text: story, frames: ["a", "b", "c", "d"]),
        ]
    )

    static func withoutTheCircle(_ page: PageLayout) throws -> PageLayout {
        var page = page
        page.unlink(after: "b")
        try page.link("b", to: "d")
        return page
    }

    static let plain = PageLayout(
        size: CGSize(width: 312, height: 330),
        items: [.text(id: "text", frame: CGRect(x: 0, y: 0, width: 312, height: 330))],
        stories: [PageStory(text: story, frames: ["text"])]
    )

    struct LivelyPage: View {
        @State var page: PageLayout

        var body: some View {
            VStack(spacing: 18) {
                LayoutCanvas(page: $page)
                    .animatesChanges()
                    .background(paper)
                Button("Add a quote") { addQuote(to: &page) }
            }
        }
    }

    static func addQuote(to page: inout PageLayout) {
        // The text opens for the quote.
        page["quote"] = .text(
            id: "quote",
            frame: CGRect(x: 0, y: 108, width: 312, height: 96),
            runaround: Runaround(.box, behavior: .makeRoom)
        )
        // The quote is as large as fits its frame: half to three times as large as it's written.
        page[story: "quote"] = PageStory(
            id: "quote",
            text: quotation,
            frames: ["quote"],
            scaling: 0.5...3
        )
    }

    static let poster = PageLayout(
        size: CGSize(width: 664, height: 330),
        items: [
            .text(id: "text", frame: CGRect(x: 0, y: 0, width: 664, height: 330),
                  columns: 2, gutter: 28),
            .picture(id: "balloon", image: balloon, frame: CGRect(x: 232, y: 15, width: 200, height: 300),
                     clippingPath: .alphaChannel()),
        ],
        stories: [
            PageStory(text: story, frames: ["text"]),
        ]
    )

    final class PosterViewController: UIViewController {
        private let canvas = LayoutCanvasView(page: poster)

        override func viewDidLoad() {
            super.viewDidLoad()
            view.backgroundColor = UIColor(paper)

            // Room around the page for the handles
            canvas.frame = view.bounds.insetBy(dx: 24, dy: 24)
            canvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(canvas)

            // Called many times while someone drags something
            canvas.onPageChange = { page in
                print("The balloon is at", page["balloon"]?.frame.origin ?? .zero)
            }
            // Called when someone taps something
            canvas.onSelectionChange = { id in
                print("Selected:", id ?? "nothing")
            }
        }
    }
}

// MARK: - PageComposer

extension Cookbook {
    static func pages(for story: AttributedString, size: CGSize) -> [PageLayout] {
        let composer = PageComposer()
        let margins = CGRect(origin: .zero, size: size).insetBy(dx: 20, dy: 24)

        // The first page gets all of the text.
        var page = PageLayout(
            size: size,
            items: [.text(id: "text", frame: margins)],
            stories: [PageStory(id: "story", text: story, frames: ["text"])]
        )
        var pages = [page]

        // What doesn't fit on it goes on the next one, and so on. The limit is there because this would
        // never end if a page were too small for even one line.
        while pages.count < 1000, let rest = composer.compose(page)[story: "story"]?.oversetText {
            page[story: "story"]?.text = rest
            pages.append(page)
        }
        return pages
    }

    struct Booklet: View {
        let pages: [PageLayout]

        var body: some View {
            TabView {
                ForEach(pages.indices, id: \.self) { index in
                    LayoutCanvas(page: .constant(pages[index]))
                        .disabled(true)
                        .background(paper)
                }
            }
            .tabViewStyle(.page)
        }
    }

    @MainActor
    static func pdf(of pages: [PageLayout], size: CGSize) -> Data {
        let composer = PageComposer()
        let sheet = CGRect(origin: .zero, size: size)
        return UIGraphicsPDFRenderer(bounds: sheet).pdfData { pdf in
            for page in pages {
                pdf.beginPage()
                composer.draw(page, in: pdf.cgContext)
            }
        }
    }

    struct Flyer: Transferable {
        let page: PageLayout

        static var transferRepresentation: some TransferRepresentation {
            DataRepresentation(exportedContentType: .pdf) { flyer in
                await pdf(of: [flyer.page], size: flyer.page.size)
            }
            .suggestedFileName("Flyer.pdf")
        }
    }

    static func share(_ page: PageLayout) -> some View {
        ShareLink(item: Flyer(page: page), preview: SharePreview("Flyer"))
    }

    static func image(of page: PageLayout) -> UIImage {
        UIGraphicsImageRenderer(size: page.size).image { image in
            UIColor.white.setFill()
            image.fill(CGRect(origin: .zero, size: page.size))
            PageComposer().draw(page, in: image.cgContext)
        }
    }

    @MainActor
    static func image(of flow: some View, width: CGFloat) -> UIImage? {
        let content = flow
            // As tall as its text
            .fixedSize(horizontal: false, vertical: true)
            // Room for hyphens and commas that stick out
            .padding(12)
            .frame(width: width)
            .background(.white)
        let renderer = ImageRenderer(content: content)
        // Three pixels to a point, as on most iPhones
        renderer.scale = 3
        return renderer.uiImage
    }

    @MainActor
    static func offerToPrint(_ pdf: Data) {
        let printer = UIPrintInteractionController.shared
        printer.printingItem = pdf
        printer.present(animated: true)
    }
}
