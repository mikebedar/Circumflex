import Circumflex
import UIKit

/// The pages to choose from.
enum DemoPage: String, CaseIterable, Identifiable {
    // Finished pages, to look at and to take apart.
    case koi, whale, ampersand, violin, arch, moon, alice, courant
    // One thing at a time.
    case magazine, pictures, outlines, runaround, quotes, sliding, room, wrapping, columns, links
    case swiftUI = "swiftui"
    case changes, scaling, words
    case uiKit = "uikit"

    static let gallery: [DemoPage] = [.koi, .whale, .ampersand, .violin, .arch, .moon, .alice, .courant]
    static let canvasPages: [DemoPage] = [
        .magazine, .pictures, .outlines, .runaround, .quotes, .sliding, .room, .wrapping, .columns, .links,
    ]
    static let flows: [DemoPage] = [.swiftUI, .changes, .scaling, .words]

    var id: Self { self }

    var title: String {
        switch self {
        case .koi: "Still Water"
        case .whale: "The Whale"
        case .ampersand: "The Twenty-Seventh Letter"
        case .violin: "What the Wood Remembers"
        case .arch: "Arch"
        case .moon: "We Choose to Go to the Moon"
        case .alice: "Down the Rabbit-Hole"
        case .courant: "The Paris Courant"
        case .magazine: "Magazine Page"
        case .pictures: "Pictures to Place"
        case .outlines: "Clipping Paths"
        case .runaround: "Runaround"
        case .quotes: "Quotes"
        case .sliding: "Sliding Lines"
        case .room: "Making Room"
        case .wrapping: "Wrapping Modes"
        case .columns: "Columns"
        case .links: "Linked Frames"
        case .swiftUI: "SwiftUI Layout"
        case .changes: "Word by Word"
        case .scaling: "Count the Ways"
        case .words: "Read Aloud"
        case .uiKit: "View Controller"
        }
    }

    var summary: String {
        switch self {
        case .koi: "A carp swims, and the text makes way"
        case .whale: "Moby-Dick, inside a whale"
        case .ampersand: "An essay on the ampersand, around one"
        case .violin: "Two columns that follow a violin"
        case .arch: "A shoe, and a line in the air under it"
        case .moon: "A speech on the part of it that’s dark"
        case .alice: "A watch, and a tale in the shape of a tail"
        case .courant: "The front page of November 22, 1783"
        case .magazine: "Everything at once. Drag the jar."
        case .pictures: "Drag one into the middle of the text"
        case .outlines: "With holes, in pieces, or cut by hand"
        case .runaround: "Around boxes, shapes and pictures"
        case .quotes: "Around other text, line by line"
        case .sliding: "Out of a balloon’s way, and back again"
        case .room: "Text that opens, and closes again"
        case .wrapping: "Four ways to break the same lines"
        case .columns: "One to four in a single frame"
        case .links: "One story through several frames"
        case .swiftUI: "Text that flows through stacks"
        case .changes: "A telegram comes in, and nothing jumps"
        case .scaling: "Type that always fills its heart"
        case .words: "Every word lights up as it’s said"
        case .uiKit: "LayoutCanvasView without SwiftUI"
        }
    }

    var symbol: String {
        switch self {
        case .koi: "fish"
        case .whale: "water.waves"
        case .ampersand: "textformat.alt"
        case .violin: "music.note"
        case .arch: "shoe"
        case .moon: "moon"
        case .alice: "hare"
        case .courant: "newspaper"
        case .magazine: "doc.richtext"
        case .pictures: "hand.draw"
        case .outlines: "scissors"
        case .runaround: "circle.dashed.rectangle"
        case .quotes: "quote.opening"
        case .sliding: "balloon"
        case .room: "eyeglasses"
        case .wrapping: "text.alignleft"
        case .columns: "rectangle.split.3x1"
        case .links: "link"
        case .swiftUI: "swift"
        case .changes: "cable.connector"
        case .scaling: "heart"
        case .words: "moon.stars"
        case .uiKit: "square.on.square"
        }
    }

    /// The page for the canvas, or `nil` for the screens that lay themselves out.
    var layout: PageLayout? {
        switch self {
        case .koi: KoiPage.layout
        case .whale: WhalePage.layout
        case .ampersand: AndPage.layout
        case .violin: ViolinPage.layout
        case .arch: ArchPage.layout
        case .moon: MoonPage.layout
        case .alice: AlicePage.layout
        case .courant: CourantPage.layout
        case .magazine: MagazinePage.layout
        case .pictures: PicturesPage.layout
        case .outlines: OutlinesPage.layout
        case .runaround: RunaroundPage.layout
        case .quotes: QuotesPage.layout
        case .sliding: SlidingPage.layout
        case .room: RoomPage.layout
        case .wrapping: WrappingPage.layout
        case .columns: ColumnsPage.layout
        case .links: LinksPage.layout
        case .swiftUI, .changes, .scaling, .words, .uiKit: nil
        }
    }

    /// What it's printed on. The others are on white.
    var paper: UIImage? {
        switch self {
        case .koi: KoiPage.paper
        case .whale: WhalePage.paper
        case .ampersand: AndPage.paper
        case .violin: ViolinPage.paper
        case .arch: ArchPage.paper
        case .moon: MoonPage.paper
        case .alice: AlicePage.paper
        case .courant: CourantPage.paper
        default: nil
        }
    }

    /// What moves on it by itself.
    var motion: PageDocument.Motion? {
        switch self {
        case .koi: PageDocument.Motion(round: KoiPage.round, items: KoiPage.carp)
        case .sliding: SlidingPage.motion
        default: nil
        }
    }

    /// Whether words travel to their new places when something on it changes.
    var animatesChanges: Bool { self == .room }

    var guides: LayoutCanvasView.Guides {
        switch self {
        case .links: [.frames, .links, .overset]
        case .columns: [.frames, .overset]
        default: .overset
        }
    }
}
