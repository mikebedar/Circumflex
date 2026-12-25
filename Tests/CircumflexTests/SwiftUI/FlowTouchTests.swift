import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// Nobody can touch anything here, but UIKit asks SwiftUI where there's a context menu, and SwiftUI goes by what a finger there
/// would touch. So whatever is to have the touches gets a menu. `hitTest` is no use before iOS 27, where it knows nothing of
/// the shapes that SwiftUI's views take touches in.
@Suite("Touches on a flow") @MainActor
struct FlowTouchTests {
    private let text = Sample.text(Sample.paragraphs(3))

    /// What it is that a tap is meant for.
    enum Target: CaseIterable { case flow, frame, button, link, flowInLink }

    @Test("A touch on the text counts for whatever the text is part of, from the first", arguments: Target.allCases)
    func touches(_ target: Target) {
        let stage = Stage(size: CGSize(width: 300, height: 300)) {
            switch target {
            case .flow: TextFlow(text) { TextFlowFrame() }.withMenu()
            case .frame: TextFlow(text) { TextFlowFrame().withMenu() }
            case .button: Button {} label: { TextFlow(text) { TextFlowFrame() } }.buttonStyle(.plain).withMenu()
            case .link: Link(destination: URL(fileURLWithPath: "/")) { TextFlow(text) { TextFlowFrame() } }.withMenu()
            case .flowInLink:
                NavigationLink { Text("Next") } label: { TextFlow(text) { TextFlowFrame() } }.buttonStyle(.plain).withMenu()
            }
        }
        for point in [CGPoint(x: 60, y: 150), CGPoint(x: 5, y: 5), CGPoint(x: 295, y: 295)] {
            #expect(stage.hasMenu(at: point), "A touch at \(point) is lost")
        }
    }

    /// What has the menu: the picture, or the frame that the text around it is in.
    enum Owner: CaseIterable { case picture, frame }

    @Test("What the text runs around keeps its own touches wherever it goes, even behind the text, and the frame has the rest",
          arguments: Owner.allCases, [false, true])
    func throughHoles(_ owner: Owner, isInFront: Bool) async {
        let model = PicturePlace(), stage = Stage(size: CGSize(width: 300, height: 300)) {
            TextFlow(text) {
                ZStack(alignment: .topLeading) {
                    TextFlowFrame().withMenu(owner == .frame).frame(width: model.width).zIndex(isInFront ? 0 : 1)
                    // One of UIKit's views, because SwiftUI has its own way with those.
                    Plain().withMenu(owner == .picture).frame(width: 80, height: 80).textFlowsAround(Circle())
                        .offset(x: model.x, y: 100)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        for (x, width) in [(20, 200), (200, 300), (110, 300)] as [(CGFloat, CGFloat)] {
            (model.x, model.width) = (x, width)
            await stage.update()
            for spot in [20, 110, 200] as [CGFloat] {
                let isPicture = spot == x, isFrame = !isPicture && spot + 40 < width
                #expect(stage.hasMenu(at: CGPoint(x: spot + 40, y: 140)) == (owner == .picture ? isPicture : isFrame),
                        "The picture is at \(x) in a frame \(width) wide, and the touch at \(spot + 40)")
            }
        }
    }

    @Test("Text that runs inside a shape can be touched there")
    func insideOut() {
        let stage = Stage(size: CGSize(width: 300, height: 300)) {
            TextFlow(text) {
                ZStack {
                    Color.clear.textFlowsAround(Circle(), isInverted: true)
                    TextFlowFrame()
                }
            }
            .withMenu()
        }
        #expect(stage.hasMenu(at: CGPoint(x: 150, y: 150)))
    }
}

@Observable @MainActor private final class PicturePlace {
    var x: CGFloat = 0
    var width: CGFloat = 300
}

private struct Plain: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { UIView() }
    func updateUIView(_ view: UIView, context: Context) {}
}

private extension View {
    @ViewBuilder func withMenu(_ hasOne: Bool = true) -> some View {
        if hasOne { contextMenu { Button("Copy") {} } } else { self }
    }
}

private extension Stage {
    /// Whether anything in the window has a context menu for someone who presses here.
    func hasMenu(at point: CGPoint) -> Bool {
        var views: [UIView] = [window]
        while let view = views.popLast() {
            for case let menu as UIContextMenuInteraction in view.interactions {
                let place = view.convert(point, from: window)
                if menu.delegate?.contextMenuInteraction(menu, configurationForMenuAtLocation: place) != nil { return true }
            }
            views += view.subviews
        }
        return false
    }
}
