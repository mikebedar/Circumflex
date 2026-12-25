import SwiftUI
import Testing
import UIKit
@testable import Circumflex

/// Things for text to run around, each with another kind of outline.
enum Thing: String, CaseIterable {
    case box, circle, rounded, arrow, ring, pieces, star, outside, sizeless, picture
    case centered, atStart, atEnd, texts, flow

    static let outset: CGFloat = 2

    @MainActor @ViewBuilder var view: some View {
        switch self {
        case .box: Color.red.frame(width: 140, height: 90).textFlowsAround(outset: Edges(Self.outset))
        case .circle: shape(Circle())
        case .rounded: shape(RoundedRectangle(cornerRadius: 36))
        case .arrow: shape(Drawing { box in
            Path { path in
                path.move(to: CGPoint(x: box.minX, y: box.midY))
                path.addLine(to: CGPoint(x: box.midX, y: box.minY))
                path.addLine(to: CGPoint(x: box.midX - 20, y: box.midY - 12))
                path.addLine(to: CGPoint(x: box.maxX, y: box.midY - 12))
                path.addLine(to: CGPoint(x: box.maxX, y: box.midY + 12))
                path.addLine(to: CGPoint(x: box.midX - 20, y: box.midY + 12))
                path.addLine(to: CGPoint(x: box.midX, y: box.maxY))
                path.closeSubpath()
            }
        })
        case .ring: shape(Ring())
        case .pieces: shape(Drawing { box in
            Path { path in
                path.addEllipse(in: CGRect(x: box.minX - 30, y: box.minY, width: 60, height: 50))
                path.addRect(CGRect(x: box.maxX - 20, y: box.midY, width: 50, height: 60))
            }
        })
        // It crosses itself, so its middle is inside twice over.
        case .star: shape(Drawing { box in
            Path { path in
                path.addLines((0..<5).map { point in
                    let angle = Double(point) * 0.8 * .pi - .pi / 2
                    return CGPoint(x: box.midX + 90 * cos(angle), y: box.midY + 90 * sin(angle))
                })
                path.closeSubpath()
            }
        })
        case .outside: shape(Drawing { box in
            Path(ellipseIn: CGRect(x: box.maxX + 30, y: box.minY - 40, width: 90, height: 130))
        })
        // SwiftUI doesn't draw a shape in a view with no size, so this one is painted beside it.
        case .sizeless:
            Color.clear.frame(width: 0, height: 0)
                .textFlowsAround(Drawing { Path(ellipseIn: CGRect(x: $0.midX - 40, y: $0.midY - 50, width: 120, height: 80)) },
                                 outset: Edges(Self.outset))
                .overlay { Ellipse().fill(.red).frame(width: 120, height: 80).offset(x: 20, y: -10) }
        case .picture:
            Image(uiImage: Self.jug).resizable().scaledToFit().frame(width: 200, height: 130)
                .textFlowsAround(outlineOf: Self.jug, outset: Edges(Self.outset), ignoresHoles: false)
        case .centered: Self.centeredText.following()
        case .atStart: Text(Self.quote()).frame(width: 140, alignment: .leading).following()
        case .atEnd: Text(Self.quote()).multilineTextAlignment(.trailing).frame(width: 140, alignment: .trailing).following()
        case .texts:
            VStack(alignment: .trailing, spacing: 0) {
                Text(Self.quote("Walden"))
                HStack(spacing: 0) {
                    // Not text, so text may run over it.
                    Color.blue.frame(width: 70, height: 10)
                    Text(Self.quote("Simplicity", size: 14))
                }
                Text(Self.quote("Thoreau", size: 30))
            }
            .following()
        // Its text doesn't start at the view's corner, nor on a whole pixel of any screen.
        case .flow: Self.centeredFlow.padding(10.1).following()
        }
    }

    @MainActor static var centeredText: some View { Text(quote()).multilineTextAlignment(.center).frame(width: 140) }
    @MainActor static var centeredFlow: some View {
        TextFlow(quote(), wrapping: .balanced) { TextFlowFrame() }.multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true).frame(width: 140)
    }

    /// Words on red, so that where they are is there to see. In 140 points, some lines are much shorter than others, and there's
    /// just a word on the ones that stick out.
    private static func quote(_ words: String = "A grandiloquent ox is unintelligible to us", size: CGFloat = 20) -> AttributedString {
        var quote = words.split(separator: " ").reduce(into: AttributedString()) { quote, word in
            var word = AttributedString(word)
            word.backgroundColor = .red
            quote += (quote.characters.isEmpty ? "" : " ") + word
        }
        quote.font = .custom("Georgia", size: size)
        quote.uiKit.font = Sample.georgia.withSize(size)
        quote.foregroundColor = .red
        return quote
    }

    @MainActor private func shape(_ shape: some Shape) -> some View {
        shape.fill(.red).frame(width: 140, height: 90).textFlowsAround(shape, outset: Edges(Self.outset), ignoresHoles: false)
    }

    /// Not the same on both sides, and not as wide as the view it's shown in.
    private static let jug = UIGraphicsImageRenderer(size: CGSize(width: 300, height: 400)).image { context in
        UIColor.red.set()
        UIBezierPath(ovalIn: CGRect(x: 10, y: 160, width: 200, height: 230)).fill()
        UIBezierPath(rect: CGRect(x: 70, y: 10, width: 80, height: 180)).fill()
        let handle = UIBezierPath(ovalIn: CGRect(x: 170, y: 60, width: 110, height: 200))
        handle.lineWidth = 18
        handle.stroke()
    }
}

struct Drawing: Shape {
    let draw: @Sendable (CGRect) -> Path
    func path(in rect: CGRect) -> Path { draw(rect) }
}

struct Ring: Shape {
    func path(in rect: CGRect) -> Path {
        let radius = max(rect.height / 2, 80), center = CGPoint(x: rect.midX, y: rect.midY)
        return Path { path in
            path.addArc(center: center, radius: radius, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
            path.closeSubpath()
            path.addArc(center: center, radius: radius - 16, startAngle: .zero, endAngle: .degrees(360), clockwise: true)
            path.closeSubpath()
        }
    }
}

/// Things that can be done to a view after it's been given its runaround.
enum Change: String, CaseIterable {
    case nothing, moved, turned, scaled, flipped, slanted, everything
}

extension View {
    @ViewBuilder func changed(_ change: Change) -> some View {
        switch change {
        case .nothing: self
        case .moved: offset(x: -90, y: 50)
        case .turned: rotationEffect(.degrees(35))
        case .scaled: scaleEffect(1.5)
        case .flipped: scaleEffect(x: -1, y: 1)
        case .slanted: rotationEffect(.degrees(30)).scaleEffect(x: 1.6, y: 0.9)
        case .everything: padding(20).rotationEffect(.degrees(-50)).scaleEffect(x: -1.3, y: 1.3).offset(x: 60, y: -20)
        }
    }
}

extension View {
    func following() -> some View { textFlowsAround(.lines, outset: Edges(Thing.outset)) }
}

extension Photograph {
    /// Checks lines that are broken wherever they're full, at any letter: they come as near to whatever is red as they should.
    func expectRedToBeFollowed(by lines: [LineFlow], _ name: String) {
        var beside = 0
        for line in lines {
            #expect(!hasRed(in: line.rect), "\(name): “\(line.text)” lies over the shape")
            if let distance = distanceToRed(leftOf: line.rect) {
                beside += 1
                #expect(abs(distance - Thing.outset) < 1.5, "\(name): “\(line.text)” starts \(distance) from the shape")
            }
            if let distance = distanceToRed(rightOf: line.rect) {
                beside += 1
                // There may be room left that the next letter was too wide for.
                #expect(distance > Thing.outset - 1.5 && distance < Thing.outset + 14,
                        "\(name): “\(line.text)” ends \(distance) from the shape")
            }
        }
        #expect(beside > 4, "\(name): there's hardly any text beside the shape")
    }

    /// How far a line's start is from the nearest red before it, if there's any level with the line.
    private func distanceToRed(leftOf line: CGRect) -> CGFloat? {
        distance(from: line) { $0.lowerBound < Int(line.minX.rounded()) } across: { line.minX - CGFloat($0.upperBound) }
    }

    /// How far a line's end is from the nearest red after it, if there's any level with the line.
    private func distanceToRed(rightOf line: CGRect) -> CGFloat? {
        distance(from: line) { $0.upperBound > Int(line.maxX.rounded()) } across: { CGFloat($0.lowerBound) - line.maxX }
    }

    private func distance(from line: CGRect, where isWanted: (Range<Int>) -> Bool, across: (Range<Int>) -> CGFloat) -> CGFloat? {
        let level = Int(line.minY.rounded())..<Int(line.maxY.rounded())
        guard level.clamped(to: red.indices).contains(where: { red[$0].contains(where: isWanted) }) else { return nil }
        return (level.lowerBound - 20..<level.upperBound + 20).clamped(to: red.indices).flatMap { y in
            red[y].filter(isWanted).map { hypot(max(0, across($0)), max(0, line.minY - CGFloat(y + 1), CGFloat(y) - line.maxY)) }
        }.min()
    }

    private func hasRed(in line: CGRect) -> Bool {
        let line = line.insetBy(dx: 0.5, dy: 0.5), start = Int(line.minX.rounded())
        let columns = start..<max(start, Int(line.maxX.rounded())), rows = Int(line.minY.rounded())..<Int(line.maxY.rounded())
        return rows.clamped(to: red.indices).contains { red[$0].contains { $0.overlaps(columns) } }
    }
}
