// Saying what's wrong with a document, for When Something Goes Wrong.

// snippet.hide
import Foundation
import Hudini
import Raylib

let url = URL(fileURLWithPath: "Resources/budget.uix")

// snippet.show
// snippet.read
@MainActor func readScript(at url: URL) -> UIScript? {
    do {
        let script = try UIScript(contentsOf: url)
        for ignored in script.ignoredAttributes {
            print("\(url.lastPathComponent), line \(ignored.line):",
                  "\(ignored.element) ignores '\(ignored.attribute)'.")
        }
        return script
    } catch {
        // The message has the line, but not the file.
        print("\(url.lastPathComponent): \(error.localizedDescription)")
        return nil
    }
}
// snippet.missing
@MainActor func reportMissing(in view: UIView) {
    let missing = view.missingImages + view.missingFonts
        + view.missingStrings
    for name in missing {
        print("Couldn't find \(name).")
    }
}
// snippet.end

if let script = readScript(at: url) {
    InitWindow(480, 300, "Troubleshooting")
    reportMissing(in: UIView(script: script))
    CloseWindow()
}
