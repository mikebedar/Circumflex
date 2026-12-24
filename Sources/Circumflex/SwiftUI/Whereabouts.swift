/// Where the text on a page went. It's equal to what it was before if the same words are in the same places, even if they've
/// been set again since.
///
/// An app is told about its text only when this changes. Text that the app makes anew each time needn't be equal to what it
/// was, because a picture in it is only ever equal to itself, and so is a color that depends on light and dark. If the app
/// were told every time, and kept what it's told in its state, there would be no end to it.
struct Whereabouts: Hashable {
    let flow: PageFlow

    func hash(into hasher: inout Hasher) { for story in flow.stories { hasher.combine(story.oversetRange) } }

    static func == (a: Whereabouts, b: Whereabouts) -> Bool {
        a.flow.stories.elementsEqual(b.flow.stories) { a, b in
            a.id == b.id && a.oversetRange == b.oversetRange && a.frames.elementsEqual(b.frames) { a, b in
                a.id == b.id && a.columns.elementsEqual(b.columns) { a, b in
                    a.rect == b.rect && a.lines.elementsEqual(b.lines) { a, b in
                        a.rect == b.rect && a.baseline == b.baseline && a.range == b.range && a.text == b.text
                    }
                }
            }
        }
    }
}
