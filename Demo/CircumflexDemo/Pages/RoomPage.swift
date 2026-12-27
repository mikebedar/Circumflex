import Circumflex
import UIKit

/// A page of a tale about somebody who won't wear glasses, with a pair of them lying in it. The text opens wherever they are, and
/// closes again behind them. It's by Edgar Allan Poe, from "The Spectacles".
enum RoomPage {
    static let layout = PageLayout(size: CGSize(width: 638, height: 850), items: [
        .text(id: "title", frame: CGRect(x: 42, y: 40, width: 554, height: 44)),
        .filled("rule", .ink, frame: CGRect(x: 42, y: 90, width: 554, height: 0.5)),
        .text(id: "tale", frame: CGRect(x: 42, y: 112, width: 554, height: 588)),
        .filled("panel", .tint, frame: CGRect(x: 331, y: 712, width: 265, height: 98)),
        .text(id: "try", frame: CGRect(x: 331, y: 712, width: 265, height: 98),
              insets: Edges(top: 14, left: 14, bottom: 10, right: 14)),
        .picture(id: "glasses", image: Spectacles.image, frame: CGRect(x: 34, y: 246, width: 262, height: 97),
                 clippingPath: .alphaChannel(),
                 runaround: Runaround(.clippingPath, outset: Edges(top: 10, left: 0, bottom: 8, right: 22), side: .largest,
                                      behavior: .makeRoom, minimumTextWidth: 160)),
    ], stories: [
        PageStory(id: "title", text: .styled("The Spectacles", Typeface.display(34), leading: 42), frames: ["title"]),
        PageStory(id: "tale", text: .body(tale, size: 17, leading: 23, alignment: .left) + .styled(
            "\nEdgar Allan Poe, 1844", Typeface.italic(12), leading: 17, color: .faint, spaceBefore: 10),
                  frames: ["tale"], wrapping: TextWrapping(.optimal)),
        PageStory(id: "try", text: .suggestions(suggestions), frames: ["try"], wrapping: .balanced),
    ])

    private static let tale = """
        As to personal endowments I am by no means deficient. On the contrary, I believe that I am well made, and possess what \
        nine-tenths of the world would call a handsome face. In height I am five feet eleven. My hair is black and curling. My \
        nose is sufficiently good. My eyes are large and gray; and although, in fact, they are weak to a very inconvenient \
        degree, still no defect in this regard would be suspected from their appearance. The weakness itself, however, has \
        always much annoyed me, and I have resorted to every remedy—short of wearing glasses. Being youthful and good-looking, I \
        naturally dislike these, and have resolutely refused to employ them. I know nothing, indeed, which so disfigures the \
        countenance of a young person, or so impresses every feature with an air of demureness, if not altogether of \
        sanctimoniousness and of age. An eye-glass, on the other hand, has a savor of downright foppery and affectation. I have \
        hitherto managed as well as I could without either. But something too much of these merely personal details, which, after \
        all, are of little importance. I will content myself with saying, in addition, that my temperament is sanguine, rash, \
        ardent, enthusiastic—and that all my life I have been a devoted admirer of the women.
        One night last winter, I entered a box at the P—— Theatre, in company with a friend, Mr. Talbot. It was an opera night, \
        and the bills presented a very rare attraction, so that the house was excessively crowded.
        """

    private static let suggestions = """
        Drag the glasses up and down. The lines that they pass close up again just as they were.
        In the inspector, under Runaround, have the text go beside them instead. Then every line below them breaks anew.
        """
}
