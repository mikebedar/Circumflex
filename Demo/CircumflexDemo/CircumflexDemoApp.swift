import SwiftUI

@main
struct CircumflexDemoApp: App {
    init() {
        if !LaunchOptions.animates { UIView.setAnimationsEnabled(false) }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .transaction { if !LaunchOptions.animates { $0.disablesAnimations = true } }
        }
    }
}

/// What the app was asked for when it was launched. UI tests launch it with `-page runaround -animations NO`.
enum LaunchOptions {
    /// The page to open, by the name of its ``DemoPage`` case.
    static let page = UserDefaults.standard.string(forKey: "page").flatMap(DemoPage.init) ?? .koi
    static let animates = UserDefaults.standard.string(forKey: "animations") != "NO"
}
