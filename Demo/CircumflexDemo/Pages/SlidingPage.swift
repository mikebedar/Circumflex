import Circumflex
import UIKit

/// A poem with a balloon going up and down through it. The lines slide aside for it and none of them breaks, because a line of a
/// poem ends where the poet ended it. It's by Christina Rossetti, from "Sing-Song".
enum SlidingPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .text(id: "poem", frame: CGRect(x: 42, y: 132, width: 554, height: 540)),
        .filled("panel", .tint, frame: CGRect(x: 331, y: 712, width: 265, height: 98)),
        .text(id: "try", frame: CGRect(x: 331, y: 712, width: 265, height: 98),
              insets: Edges(top: 14, left: 14, bottom: 10, right: 14)),
        balloon(Balloon.image, at: 0),
    ], stories: [
        PageStory(id: "title", text: .styled("The wind is passing by", Typeface.display(34), leading: 42), frames: ["title"]),
        PageStory(id: "poem", text: poem, frames: ["poem"]),
        PageStory(id: "try", text: .suggestions(suggestions), frames: ["try"], wrapping: .balanced),
    ])

    /// Up and down again in eighteen seconds.
    static var motion: PageDocument.Motion {
        let image = Balloon.image
        return PageDocument.Motion(round: 18) { [balloon(image, at: $0)] }
    }

    /// The balloon some part of the way up and down again, from 0 to 1. It sways a little.
    nonisolated private static func balloon(_ image: UIImage, at time: CGFloat) -> PageItem {
        let turn = 2 * .pi * time
        return .picture(id: "balloon", image: image,
                        frame: CGRect(x: 36 + 8 * sin(2 * turn), y: 368 - 272 * sin(turn), width: 132, height: 198),
                        clippingPath: .alphaChannel(),
                        runaround: Runaround(.clippingPath, outset: 14, side: .right, behavior: .slideAside))
    }

    /// Every other line is indented, and there's some space between the verses.
    private static let poem: NSAttributedString = {
        let lines = """
            Who has seen the wind?
            Neither I nor you:
            But when the leaves hang trembling
            The wind is passing thro’.
            Who has seen the wind?
            Neither you nor I:
            But when the trees bow down their heads
            The wind is passing by.
            """.split(separator: "\n").enumerated().map { index, line in
                NSAttributedString.styled(line + "\n", Typeface.italic(33), leading: 46, indent: index.isMultiple(of: 2) ? 0 : 33,
                                          spaceBefore: index == 4 ? 30 : 0)
            }
        return lines.reduce(NSAttributedString()) { $0 + $1 } + .styled(
            "Christina Rossetti, Sing-Song: A Nursery Rhyme Book", Typeface.italic(12), leading: 17, color: .faint, spaceBefore: 20)
    }()

    private static let suggestions = """
        Drag the balloon through the poem. Every line stays whole, and goes back when the balloon has gone.
        In the inspector, under Runaround, have the text go beside it instead, and see what becomes of the lines.
        """
}
