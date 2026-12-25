import Circumflex
import UIKit

/// The front page of a newspaper that never was, about something that did happen.
enum CourantPage {
    static let paper = UIImage.plain(UIColor(red: 0.958, green: 0.938, blue: 0.890, alpha: 1))
    static let layout = PageLayout(size: CGSize(width: 720, height: 960), items: [
        .text(id: "masthead", frame: CGRect(x: 36, y: 26, width: 648, height: 76)),
        .filled("rule 1", ink, frame: CGRect(x: 36, y: 106, width: 648, height: 2.4)),
        .filled("rule 2", ink, frame: CGRect(x: 36, y: 110.4, width: 648, height: 0.6)),
        .text(id: "date", frame: CGRect(x: 36, y: 114, width: 648, height: 14)),
        .filled("rule 3", ink, frame: CGRect(x: 36, y: 131, width: 648, height: 0.6)),
        .text(id: "headline", frame: CGRect(x: 60, y: 142, width: 600, height: 108)),
        .text(id: "deck", frame: CGRect(x: 130, y: 246, width: 460, height: 40)),
        .text(id: "flight", frame: CGRect(x: 36, y: 296, width: 648, height: 410), columns: 2, gutter: 18),
        .picture(id: "balloon", image: Balloon.image, frame: CGRect(x: 360 - 384 / 3, y: 322, width: 384 / 1.5, height: 384),
                 clippingPath: .alphaChannel(), runaround: Runaround(.clippingPath, outset: 13)),
        .filled("rule 4", ink, frame: CGRect(x: 36, y: 713, width: 648, height: 1.6)),
        .text(id: "second headline", frame: CGRect(x: 36, y: 720, width: 250.2, height: 52)),
        .text(id: "animals", frame: CGRect(x: 36, y: 775, width: 250.2, height: 152), columns: 2, gutter: 15),
        .filled("rule 5", ink, frame: CGRect(x: 293.4, y: 724, width: 0.6, height: 200)),
        .text(id: "notices 1", frame: CGRect(x: 301.2, y: 721, width: 117.6, height: 204)),
        .text(id: "notices 2", frame: CGRect(x: 433.8, y: 721, width: 117.6, height: 204)),
        .text(id: "notices 3", frame: CGRect(x: 566.4, y: 721, width: 117.6, height: 204)),
    ], stories: [
        PageStory(id: "masthead", text: .styled("The Paris Courant", bold(66), leading: 74, color: ink, alignment: .center),
                  frames: ["masthead"]),
        PageStory(id: "date", text: date, frames: ["date"]),
        PageStory(id: "headline", text: .styled("Two Men Leave the Earth and Come Back in Time for Supper", bold(42), leading: 47,
                                                color: ink, alignment: .center),
                  frames: ["headline"], wrapping: TextWrapping(.balanced)),
        PageStory(id: "deck", text: .styled(deck, UIFont(name: "BodoniSvtyTwoITCTT-BookIta", size: 16)!, leading: 19, color: ink,
                                            alignment: .center), frames: ["deck"], wrapping: TextWrapping(.balanced)),
        PageStory(id: "flight", text: .prose(flight, book(11.7), leading: 14.1, color: ink), frames: ["flight"],
                  wrapping: .bookish),
        PageStory(id: "second headline", text: .styled("A Sheep, a Duck and a Rooster Went First", bold(22.5), leading: 25,
                                                       color: ink),
                  frames: ["second headline"], wrapping: TextWrapping(.balanced)),
        PageStory(id: "animals", text: .prose(animals, small, leading: 11.6, color: ink), frames: ["animals"],
                  wrapping: .bookish),
        PageStory(id: "notices 1", text: weather + figures, frames: ["notices 1"], wrapping: .bookish),
        PageStory(id: "notices 2", text: correction + lost + found, frames: ["notices 2"], wrapping: .bookish),
        PageStory(id: "notices 3", text: situations + toLet, frames: ["notices 3"], wrapping: .bookish),
    ])

    private static let ink = UIColor(red: 0.12, green: 0.11, blue: 0.10, alpha: 1)
    private static let small = book(9.8)

    private static func bold(_ size: CGFloat) -> UIFont { UIFont(name: "BodoniSvtyTwoITCTT-Bold", size: size)! }
    /// With figures that go up and down like small letters.
    private static func book(_ size: CGFloat) -> UIFont { UIFont(name: "BodoniSvtyTwoOSITCTT-Book", size: size)! }

    /// Three things on one line, which are held apart by tab stops.
    private static let date: NSAttributedString = {
        let text = NSAttributedString.styled("No. 326\tSATURDAY, NOVEMBER 22, 1783\tTHREE SOUS",
                                             UIFont(name: "BodoniSvtyTwoITCTT-Book", size: 9.5)!,
                                             leading: 13, color: ink, tracking: 1.2)
        return text.withTabs([NSTextTab(textAlignment: .center, location: 324), NSTextTab(textAlignment: .right, location: 646)])
    }()

    private static func notice(_ heading: String, _ text: String) -> NSAttributedString {
        title(heading) + .styled(text + "\n", small, leading: 11.7, color: ink, alignment: .justified)
    }

    private static func title(_ text: String) -> NSAttributedString {
        .styled(text + "\n", bold(11.5), leading: 14, color: ink, alignment: .center, spaceBefore: 9, spaceAfter: 2)
    }

    private static let weather = notice(
        "The Weather", "Fresh wind from the north-west. Clouds, and among them at two, something blue.")

    private static let figures: NSAttributedString = {
        let rows = [
            ("Height", "70 feet"), ("Width", "46 feet"), ("Cubic feet", "60,000"), ("Burden", "1,700 pounds"), ("Souls", "2"),
        ]
        let table = rows.map { name, figure in "\(name)\t\(figure)\n" }.joined()
        return title("The Globe in Figures")
            + .styled(table, small, leading: 12, color: ink).withTabs([NSTextTab(textAlignment: .right, location: 117.6)])
    }()

    private static let correction = notice(
        "A Correction", "We said on Thursday that it was impossible. It is not. The Courant regrets the error.")
    private static let lost = notice("Lost", """
        Between La Muette and the Butte-aux-Cailles, from a great height, a hat. The finder may keep it, but is asked to say \
        where it came down.
        """)
    private static let found = notice("Found", "In the wood of Vaucresson, one duck. Answers to nothing.")
    private static let situations = notice("Situations", """
        SEAMSTRESSES can find work in the rue de Montreuil, with M. Réveillon, maker of wallpaper and now also of balloons. A \
        head for heights is not required.
        """)
    private static let toLet = notice(
        "To Let", "An upper floor near the Invalides. Quiet, with a wide view of the sky, empty until yesterday.")

    private static let deck = """
        From the garden of La Muette to a hill beyond the city wall, by way of the sky, in five-and-twenty minutes
        """

    private static let flight = """
        At six minutes before two yesterday afternoon, in the garden of the château of La Muette, two men stepped onto a \
        gallery of wicker under a globe of blue cloth and paper, threw straw on a fire, and went up into the sky. They are M. \
        Pilâtre de Rozier, a teacher of physics in the rue Sainte-Avoye, and the marquis d’Arlandes, a major of infantry. It \
        has never been done before. They were gone for twenty-five minutes, came down beyond the southern wall between two \
        windmills, and neither is hurt.
        The King had wished to send two condemned criminals, on the ground that they would hardly be missed. M. de Rozier \
        asked whether the honor of being the first to leave the earth ought to go to a pair of thieves, and the marquis, who \
        knows people, took the question to Versailles. His Majesty gave way, and has asked to be told how it went.
        The morning was cold, with wind and broken cloud. At the first trial the machine pulled against its ropes, tore, and \
        came down scorched. Some of the crowd, who had been promised a wonder, began to say that they had been promised \
        nothing else for a month. But there were women present who could sew, and in less than two hours the globe was whole \
        again and pulling at its ropes like a dog that has seen another dog.
        Then it rose, and nobody cheered. That is what all who were there speak of: several thousand people, and not a sound. \
        When it was above the trees the travelers took off their hats and bowed. It crossed the river, passed between the \
        Military School and the Invalides, and went over the roofs of Saint-Germain, while the whole town ran out into the \
        streets and climbed the towers of Notre-Dame.
        On board, by the marquis’s own account, things were less solemn. He was taken up with the view. M. de Rozier told him \
        that if he looked at the river in that fashion he would soon be bathing in it, and would he see to the fire. A little \
        later he heard something crack, and saw that the globe was full of small round holes with bright edges, and that they \
        were growing. He put them out with a wet sponge on a stick. He then proposed that they should land. They looked at \
        what was underneath them, which was Paris, and thought better of it.
        They flew on, missed the mills by a little, let the fire go down, and landed as softly as a sheet on a bed, five miles \
        from where they had started. Because of the heat M. de Rozier had taken off his coat. The crowd got to it before he \
        did, and tore it into keepsakes. There was straw left for another hour. Both men were back in time for supper, \
        M. de Rozier in a coat that was not his.
        Dr. Franklin, who had watched from his terrace at Passy, was asked what possible use it could be. He asked in his turn \
        what use there was in a newborn child. The man who had put the question went home to think it over.
        """

    private static let animals = """
        They weren’t the first, strictly speaking. On the nineteenth of September, at Versailles, before the King, the Queen \
        and half of Paris, a sheep, a duck and a rooster went up under a smaller globe in a cage of wicker, rose to the height \
        of six steeples, and came down in the wood of Vaucresson eight minutes later. M. de Rozier, who was among the first on \
        the spot, found the sheep eating.
        The rooster had a broken wing, and for some days the learned were of the opinion that the upper air is bad for \
        poultry. It has since come out that the sheep had kicked it.
        The duck, which had been taken along because it is used to flying, had nothing to add. The sheep now lives with the \
        Queen, and on Sundays people come to ask what it was like up there. So far it has not said.
        """
}
