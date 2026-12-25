import Testing
import UIKit
@testable import Circumflex

@Suite("Setting a page with many things on it")
struct PageComposerTests {
    /// Sheets one under another with one story flowing through them, and pictures cut out along their edges on every sheet. Every
    /// picture is an image of its own, as they are in a real document.
    private static func document(sheets: Int, pictures: Int) -> PageLayout {
        let sheet = CGSize(width: 300, height: 400), column = CGRect(x: 20, y: 20, width: 260, height: 360)
        var page = PageLayout(size: CGSize(width: sheet.width, height: sheet.height * CGFloat(sheets)))
        page.items = (0..<sheets).map { number in
            .text(id: "text \(number)", frame: column.offsetBy(dx: 0, dy: sheet.height * CGFloat(number)), columns: 2)
        }
        for number in 0..<sheets * pictures {
            let image = UIGraphicsImageRenderer(size: CGSize(width: 20, height: 20)).image {
                $0.cgContext.fillEllipse(in: CGRect(x: 2, y: 2, width: 16, height: 16))
            }
            let place = CGPoint(x: 30 + 47 * CGFloat(number % 5), y: 40 + sheet.height * CGFloat(number / pictures)
                + 31 * CGFloat(number % pictures))
            page.items.append(.picture(id: "picture \(number)", image: image,
                                       frame: CGRect(origin: place, size: CGSize(width: 40, height: 40)),
                                       clippingPath: .alphaChannel()))
        }
        page.stories = [PageStory(id: "story", text: Sample.text(Sample.paragraphs(sheets * 2)),
                                  frames: (0..<sheets).map { "text \($0)" })]
        return page
    }

    @Test("A picture is in the way of whatever it's in front of, wherever it's moved to and whatever is done to it")
    func movedAbout() {
        let composer = PageComposer()
        var page = Self.document(sheets: 5, pictures: 2)
        func check(_ step: Comment) {
            #expect(composer.compose(page).differences(from: PageComposer().compose(page)) == [], step)
        }
        check("to begin with")
        for y in stride(from: CGFloat(1900), through: -100, by: -160) {
            page["picture 9"]?.frame = CGRect(x: 100, y: y, width: 90, height: 110)
            check("moved to \(y)")
        }
        page["picture 9"]?.frame = CGRect(x: 0, y: 380, width: 300, height: 60)
        check("on two sheets at once")
        page.sendToBack("picture 9")
        check("behind the text")
        page.bringToFront("picture 9")
        check("in front again")
        page["picture 9"]?.runaround = nil
        check("without a runaround")
        page["picture 9"]?.runaround = Runaround(.box, outset: 30)
        page["text 1"]?.radians = 0.2
        check("with another, and a frame turned")
        page.remove("picture 9")
        check("gone")
    }

    /// What matters is that a step doesn't take longer the more there is on the page that it has nothing to do with. The time is
    /// what this thread has spent working, so it doesn't depend on what else the machine is doing.
    @Test("Moving one of hundreds of pictures takes next to nothing of the time that setting the page did")
    func manyPictures() {
        let composer = PageComposer()
        var page = Self.document(sheets: 30, pictures: 9)
        func time(_ body: () -> Void) -> UInt64 {
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            body()
            return clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start
        }
        let first = time { _ = composer.compose(page) }
        let steps = (1...9).map { step in
            page["picture 269"]?.frame.origin.y -= 7
            return time { _ = composer.compose(page) }
        }
        #expect(steps.sorted()[4] < first / 20, "the page took \(first / 1_000_000) ms, and steps \(steps.map { $0 / 1000 }) µs")
    }
}
