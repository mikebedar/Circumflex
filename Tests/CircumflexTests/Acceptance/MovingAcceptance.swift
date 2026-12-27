import Testing
import UIKit
@testable import Circumflex

/// Somebody works on a page: moves, resizes and turns things, changes the text, the columns, the links and every setting, and
/// goes back. One composer watches, and keeps what it can from one step to the next, so the danger is that it keeps too much.
@Suite("Moving and resizing")
struct MovingAcceptance {
    /// Most of these have found a mistake before. `CIRCUMFLEX_LONG=1 Scripts/test.sh MovingAcceptance` follows a great many more,
    /// and goes on for longer with each.
    static let scripts: [(PageScript.Theme, UInt64)] = isLong ? many : [
        (.clippingPaths, 2), (.clippingPaths, 19), (.runarounds, 1), (.runarounds, 2), (.wrapping, 1), (.wrapping, 16),
        (.columns, 3), (.columns, 22), (.links, 1), (.links, 17), (.text, 1), (.text, 12), (.pages, 6), (.pages, 21),
        (.rightToLeft, 2), (.rightToLeft, 37), (.quotes, 12), (.quotes, 22), (.quotes, 69), (.quotes, 145), (.everything, 15),
        (.everything, 16), (.everything, 41), (.sliding, 1), (.sliding, 2),
        (.opening, 1), (.opening, 21), (.opening, 23), (.opening, 29), (.opening, 58), (.opening, 76),
    ]
    /// Sixty with every theme. `CIRCUMFLEX_LONG=quotes` follows only the ones with that theme, and `CIRCUMFLEX_SEEDS=61-90` some
    /// that nobody has tried yet.
    private static let many: [(PageScript.Theme, UInt64)] = {
        let themes = PageScript.Theme.allCases, chosen = themes.filter { $0.rawValue == longing }
        return (chosen.isEmpty ? themes : chosen).flatMap { theme in seeds(1...60).map { (theme, $0) } }
    }()

    @Test("Whatever is done to a page, every rule holds after each step, and it's set just as if it had always been that way",
          arguments: scripts)
    func anything(theme: PageScript.Theme, seed: UInt64) {
        let script = PageScript(theme, seed: seed, steps: isLong ? 100 : 25)
        follow(script, "\(theme) \(seed)")
        // What's drawn is the same as well.
        let page = script.page, composer = PageComposer()
        var desk = PageScript.Desk(), flow = composer.compose(desk.page)
        for step in [script.start] + script.steps {
            desk.take(step)
            flow = composer.compose(desk.page)
        }
        let difference = Ink.text(of: page, flow).difference(from: Ink.text(of: page, PageComposer().compose(page)))
        #expect(difference.amount < 0.02, "it looks different at \(difference.place) after \(theme) \(seed)")
    }

    // MARK: One setting at a time

    private static let around = Runaround(.clippingPath, outset: 8, ignoresHoles: false)
    private static let ring = PageItem.Picture(Artwork.ring.image, clippingPath: .alphaChannel())
    private static let frame = PageItem.TextFrame(columns: 2, insets: 6)

    /// Every setting there is, each changed by itself.
    private static let settings: [PageEdit] = {
        func each<Value>(_ value: Value, _ edit: (Value) -> PageEdit, _ changes: [(inout Value) -> Void]) -> [PageEdit] {
            changes.map { change in
                var changed = value
                change(&changed)
                return edit(changed)
            }
        }
        return each(around, { .runaround("picture", $0) }, [
            { $0.shape = .box }, { $0.outset = 21 }, { $0.outset.left = 0 }, { $0.side = .left }, { $0.behavior = .jumpOver },
            { $0.behavior = .slideAside }, { $0.behavior = .makeRoom }, { $0.isInverted = true }, { $0.ignoresHoles = true },
            { $0.minimumTextWidth = 105 },
        ]) + each(ring, { .picture("picture", $0) }, [
            { $0.image = Artwork.pear.image }, { $0.scaling = .fill }, { $0.clippingPath = .ellipse }, { $0.clippingPath = nil },
            { $0.clippingPath = .alphaChannel(threshold: 0.9) }, { $0.clippingPath = .alphaChannel(noise: 0.3) },
            { $0.clippingPath = .alphaChannel(smoothness: 0.05) },
        ]) + each(frame, { .divide("text", $0) }, [
            { $0.columns = 3 }, { $0.gutter = 30 }, { $0.insets.top = 20 },
        ]) + each(.standard, { .wrap("story", $0) }, [
            { $0.mode = .balanced }, { $0.mode = .optimal }, { $0.mode = .character }, { $0.hyphenates = true },
            { $0.hangsPunctuation = true }, { $0.spreadsLetters = true },
        ])
    }()

    /// That's what happens when somebody drags a slider, and if a composer has forgotten that one setting makes a difference to
    /// what it keeps, nothing else will have changed to put it right.
    @Test("Any one setting can be changed by itself, and changed back, and the text follows", arguments: settings)
    func oneSetting(change: PageEdit) {
        let start: [PageEdit] = [
            .add(.text(id: "text", frame: CGRect(x: 40, y: 40, width: 420, height: 420))), .divide("text", Self.frame),
            .add(PageItem(id: "picture", frame: CGRect(x: 50, y: 120, width: 270, height: 220), runaround: Self.around,
                          content: .picture(Self.ring))),
            .write("story", Copy([.init(.justified, 130), .init(.english, 130, seed: 2)])), .place("story", in: ["text"]),
        ]
        follow(PageScript(start: start, steps: [[change], [.goBack(1)]]))
        let before = PageScript(start: start).page, after = PageScript(start: start, steps: [[change]]).page
        #expect(!PageComposer().compose(after).differences(from: PageComposer().compose(before)).isEmpty,
                "it makes no difference to this page, so this shows nothing")
    }

    /// Found at random. While TextKit sets one paragraph it goes through others with no idea of how wide they should be, and
    /// what it made of them must never come back as if it were the real thing. It takes this much to see it happen.
    @Test("Typing below a paragraph and deleting text above it leaves its lines as wide as its column")
    func passedOver() {
        func words(_ count: Int, _ seed: UInt64) -> Copy.Paragraph { .init(.english, count, seed: seed) }
        let headline = Copy.Paragraph(.headline, 8, seed: 156), indented = Copy.Paragraph(.indents, 13, seed: 604)
        let japanese = Copy.Paragraph(.japanese, 58, seed: 124)
        let texts: [[Copy.Paragraph]] = [
            [words(11, 95), words(1, 880), words(0, 496), words(0, 231)],
            [words(1, 965), indented, japanese, words(34, 563), words(11, 95), words(1, 880), words(0, 496), words(0, 231)],
            [words(1, 965), indented, japanese, words(34, 563), words(8, 156), words(1, 880), words(0, 496), words(0, 231)],
            [words(1, 965), words(13, 604), .init(.japanese, 57, seed: 124), words(34, 563), headline, words(1, 880),
             words(0, 231)],
            [words(0, 209), indented, japanese, words(34, 563), headline, words(1, 880), words(0, 231)],
            [words(0, 209), indented, japanese, words(34, 563), headline, words(0, 542), words(0, 231)],
            [words(34, 563), headline, words(0, 542), words(0, 231)],
        ]
        var steps = texts.dropFirst().map { [PageEdit.write("story", Copy($0))] }
        steps.insert([.move("text", to: CGPoint(x: 33, y: -13))], at: 3)
        follow(PageScript(start: [
            .add(.text(id: "text", frame: CGRect(x: 16, y: 19, width: 317, height: 894),
                       insets: Edges(top: 4, left: 10, bottom: 12, right: 2))),
            .add(.picture(id: "picture", image: Artwork.photograph.image, frame: CGRect(x: 344, y: 400, width: 99, height: 117),
                          runaround: Runaround(.box, outset: 0))),
            .place("story", in: ["text"]),
            .write("story", Copy(texts[0])),
        ], steps: steps))
    }
}
