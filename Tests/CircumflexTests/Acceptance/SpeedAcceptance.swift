import Testing
import UIKit
@testable import Circumflex

@Suite("Speed")
struct SpeedAcceptance {
    /// The time is what this thread has spent working. That can double when the machine is busy, because the work goes to its
    /// slower cores. The limits leave room for that, and are still far below what it takes to set all of the text again.
    @Test("A story of 3,000 words over eight columns keeps up with what's dragged through it",
          arguments: ["a picture", "a quote", "something lines slide aside for"])
    func drag(_ thing: String) {
        let composer = PageComposer(), text = Copy.english(3000, paragraphs: 30).text, quote = Copy.english(60, seed: 2).text
        let ampersand = ClippingPath.path(UnitPath.named["letters(\"&\")"]!)
        let picture = PageItem.Picture(Artwork.photograph.image, scaling: .stretch, clippingPath: ampersand)
        func page(_ step: Int) -> PageLayout {
            let frame = CGRect(x: 40 + 9 * CGFloat(step), y: 60 + 13 * CGFloat(step), width: 260, height: 300)
            let item = thing == "a quote" ? PageItem.text(id: "thing", frame: frame, runaround: Runaround(.lines, outset: 10))
                : PageItem(id: "thing", frame: frame, runaround: Runaround(
                    .clippingPath, outset: 10, behavior: thing == "a picture" ? .beside : .slideAside), content: .picture(picture))
            var page = PageLayout.filled(with: text, width: 1000, height: 2900, PageItem.TextFrame(columns: 8), under: [item])
            if thing == "a quote" {
                page.stories.append(PageStory(id: "quote", text: quote, frames: ["thing"], wrapping: .balanced))
            }
            return page
        }
        func seconds(_ body: () -> Void) -> Double {
            let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
            body()
            return Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e9
        }
        #expect(!PageComposer().compose(page(0)).stories[0].isOverset, "not all of it is on the page")
        let first = seconds { _ = composer.compose(page(0)) }
        let steps = (1...80).map { step in seconds { _ = composer.compose(page(step)) } }.sorted()
        #expect(first < 2, "the first time took \(first) seconds")
        #expect(steps[40] < 0.1, "half of the steps took \(steps[40]) seconds or more")
        #expect(steps[76] < 0.3, "the slowest took \(steps[76...].map { $0 })")
    }
}
