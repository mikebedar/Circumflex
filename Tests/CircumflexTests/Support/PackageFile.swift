import Foundation

/// One of the package's own files, such as the README, for tests that make sure it's still right.
struct PackageFile {
    /// The folder the package was in when the tests were built. On a device there's nothing there.
    private static let package = URL(filePath: #filePath).appending(path: "../../../..").standardized
    static let areThere = (try? package.appending(path: "Package.swift").checkResourceIsReachable()) ?? false

    let text: String
    private var lines: [Substring] { text.split(separator: "\n", omittingEmptySubsequences: false) }

    /// - Parameter path: Where the file is in the package.
    init(_ path: String) throws { text = try String(contentsOf: Self.url(path), encoding: .utf8) }

    static func url(_ path: String) -> URL { package.appending(path: path) }

    /// The blocks of Swift code in a document.
    var code: [[Substring]] {
        var blocks: [[Substring]] = [], isCode = false
        for line in lines {
            switch line {
            case "```swift": (isCode, blocks) = (true, blocks + [[]])
            case "```": isCode = false
            default: if isCode { blocks[blocks.count - 1].append(line) }
            }
        }
        return blocks
    }

    /// Whether a block of code is somewhere in here, however far it's indented. In a document nothing is `static` or `private`,
    /// and what it imports goes without saying here.
    func has(_ code: [Substring]) -> Bool {
        let lines = lines.map { $0.replacing(#/^( *)(static|private) /#) { String($0.1) } }
        let code = code.drop { $0.isEmpty || $0.hasPrefix("import ") }
        guard let first = code.first, code.count <= lines.count else { return false }
        return (0...lines.count - code.count).contains { start in
            guard lines[start].hasSuffix(first) else { return false }
            let indentation = lines[start].dropLast(first.count)
            guard indentation.allSatisfy({ $0 == " " }) else { return false }
            return zip(lines[start...], code).allSatisfy { $0 == ($1.isEmpty ? "" : indentation + $1) }
        }
    }
}
