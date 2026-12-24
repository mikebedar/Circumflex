// swift-tools-version: 6.2
import PackageDescription

// Page layout for iOS, set with TextKit 2: pictures with clipping paths, text that runs around them, columns, linked frames, and
// lines that are broken for the look of the whole paragraph. UIKit and SwiftUI have one engine between them.
let package = Package(
    name: "Circumflex",
    platforms: [.iOS(.v18)],
    products: [
        .library(name: "Circumflex", targets: ["Circumflex"]),
    ],
    targets: [
        .target(name: "Circumflex"),
        .testTarget(name: "CircumflexTests", dependencies: ["Circumflex"]),
    ],
    swiftLanguageModes: [.v6]
)
