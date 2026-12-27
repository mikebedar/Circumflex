import UIKit
@testable import Circumflex

extension PageItem {
    /// Whether the lines behind it slide aside for it, and are set as if it weren't there.
    var slidesLines: Bool { runaround?.behavior == .slideAside && runaround?.isInverted == false }
    /// Whether the text behind it is set as if it weren't there, and is then opened for it.
    var opensText: Bool { runaround?.behavior == .makeRoom && runaround?.isInverted == false }
}

extension PageLayout {
    /// The page without anything that lines slide aside for being in the way of them.
    var withoutSliding: PageLayout {
        var page = self
        for index in page.items.indices where page.items[index].slidesLines { page.items[index].runaround = nil }
        return page
    }

    /// The page without anything that text opens for being in the way of it.
    var withoutOpenings: PageLayout {
        var page = self
        for index in page.items.indices where page.items[index].opensText { page.items[index].runaround = nil }
        return page
    }

    /// The page with text going around the lines of other text where those are in a flow, wherever they'd be on this page.
    func following(_ flow: PageFlow) -> PageLayout {
        var page = self
        for (index, item) in items.enumerated() where item.runaround?.shape == .lines {
            let shape = flow.followed(item).runaround?.shape ?? .box
            page.items[index].runaround?.shape = shape == .lines ? .box : shape
        }
        return page
    }
}
