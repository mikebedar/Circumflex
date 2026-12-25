import Circumflex
import UIKit

/// Text as the surface of a pond, with a carp in it.
enum KoiPage {
    static let layout = PageLayout(size: CGSize(width: 900, height: 600), items: [
        .text(id: "title", frame: CGRect(x: 794, y: 46, width: 56, height: 320)),
        .text(id: "water", frame: CGRect(x: 56, y: 54, width: 704, height: 456), columns: 2, gutter: 34),
    ] + carp(at: 0).map { $0.labeled("A carp from above") }, stories: [
        // Still water, one character to a line.
        PageStory(id: "title", text: .styled("静\nか\nな\n水", mincho, leading: 46, color: ink, alignment: .center),
                  frames: ["title"]),
        PageStory(id: "water", text: .prose(water, hoefler, leading: 17.8, color: ink), frames: ["water"], wrapping: .bookish),
    ])

    /// How long the carp takes to come back to where it was, in seconds.
    static let round: TimeInterval = 16

    /// The carp some part of the way around, from 0 to 1. It can be drawn away from the main thread, ahead of time.
    nonisolated static func carp(at time: CGFloat) -> [PageItem] {
        // Up between the columns, and back around through the first of them.
        let round = Round(past: [
            (406, 300), (404, 200), (378, 112), (306, 70), (222, 66), (142, 88), (96, 160), (92, 270), (112, 380), (182, 452),
            (280, 476), (364, 446), (402, 380),
        ].map { CGPoint(x: $0, y: $1) })
        let koi = Koi(length: 292, on: round, at: time, beats: 12)
        return [
            .picture(id: "carp", image: koi.image(), frame: koi.frame,
                     runaround: Runaround(.contour(.path(koi.outline)), outset: 14, side: .largest, minimumTextWidth: 122)),
        ]
    }

    private static let ink = UIColor(red: 0.13, green: 0.17, blue: 0.18, alpha: 1)
    private static let hoefler = UIFont(name: "HoeflerText-Regular", size: 12.8)!
    private static let mincho = UIFont(name: "HiraMinProN-W3", size: 37)!

    /// Paper with a little green in it, and a few rings where something came up.
    static let paper = UIImage.drawn("Still water", CGSize(width: 1800, height: 1200)) { context in
        let all = CGPath(rect: CGRect(x: 0, y: 0, width: 1800, height: 1200), transform: nil)
        let near = UIColor(red: 0.925, green: 0.940, blue: 0.915, alpha: 1)
        let far = UIColor(red: 0.845, green: 0.890, blue: 0.875, alpha: 1)
        context.pour([near, far], into: all, from: .zero, to: CGPoint(x: 1300, y: 1200))
        for (x, y, count) in [(1500, 910, 7), (420, 1010, 6), (900, 90, 4)] as [(CGFloat, CGFloat, Int)] {
            for ring in 1...count {
                let r = CGFloat(ring) * 30 + CGFloat(ring * ring) * 2.4
                let light = UIColor(white: 1, alpha: 0.62 * (1 - CGFloat(ring) / CGFloat(count + 1)))
                context.stroke(.oval(CGRect(x: x - r, y: y - r * 0.93, width: 2 * r, height: 1.86 * r)), light, width: 2.6)
            }
        }
    }

    private static let water = """
        In the garden behind the temple there is a pond, and in the pond there is a carp, and nobody is in a hurry there. There \
        is no sign. You come in from the street with errands still going round in your head, you sit down on the stone, and the \
        water looks back at you. After a while something red turns over in the deep part, without a sound. After a while you \
        notice that you have stopped counting.
        It came as a present, in a bucket, from a man who had nothing else to give and didn’t like to come with empty hands. \
        Nobody remembers what he was thanking the temple for. The carp may. They’re said to live for two hundred years, and \
        though it isn’t true, nobody here has corrected it.
        The gardener has fed it for forty years. He doesn’t call it, he says. He only stands where he stood yesterday. It’s \
        older than his daughter. He can’t say why it swims the way it does, never straight, always leaning a little to one side, \
        as if the water were full of furniture that only a carp could see.
        Children always ask what it’s called. It isn’t called anything. Once a thing has a name, he says, you begin to wait for \
        it, and a pond is no place to be waiting for anything.
        If you stay long enough it comes to you. It wants nothing from you, or nothing that you have. It hangs in the green \
        water under your shoes and opens and closes its mouth, like somebody in church who has forgotten the words. Then, at \
        some signal that you can’t see, it turns away and leaves you to finish your thought.
        Watch it go by between the stones. It doesn’t push the water away. It leans, and the water makes room, and runs along \
        its side from the nose to the tail, and closes again behind it as if nothing had happened. Nothing has. That is all \
        there is to see, and people come a long way for it.
        In winter it goes down to the bottom and stops. Snow lies on the ice, and you would think that nobody lived there. Every \
        morning the gardener melts a hole in the ice with hot water from a kettle, so that the carp can breathe. He doesn’t call \
        it work. Then there’s a day in March when it comes up and looks at him as if he had only just left.
        In the evening he shuts the gate. The last rings go out to the edge, touch it, and come back smaller. Then the pond is \
        a sheet of paper again, and somewhere under it, slowly, something red is being written.
        """
}
