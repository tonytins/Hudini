// The demo's own content. Hudini leaves CST text to games, and the demo reads its text with SwiftCST,
// as games do, so this lives here rather than in Hudini's tests.

import Foundation
import Hudini
import SwiftCST
import Testing

private func demoResource(_ name: String) -> URL {
    URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .appendingPathComponent("../../Sources/hudini-demo/Resources/\(name)")
        .standardizedFileURL
}

@Test func theDemoHasTextForEveryStringItsInterfacesUse() throws {
    let directory = demoResource("uitext")
    let text = UIText(directory: directory)
    let tableIDs = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        .compactMap { name in name.split(separator: "_").first.flatMap { Int($0) } }
    let appearance = try Appearance(contentsOf: demoResource("appearance.xml"))
    let documents = [
        try UIScript(contentsOf: demoResource("livepanel1024.uix"), appearance: appearance),
        try UIScript(contentsOf: demoResource("statspanel.uix"), appearance: appearance),
        try UIScript(contentsOf: demoResource("optionspanel.uix"), appearance: appearance),
        try UIScript(contentsOf: demoResource("movelot.uix"), appearance: appearance),
        try UIScript(uisContentsOf: demoResource("lemonadestand.uis")),
        try UIScript(uisContentsOf: demoResource("debugbar.uis")),
        try UIScript(contentsOf: demoResource("pearos/notes.uix"))
    ]

    #expect(tableIDs.count == 7)
    for id in tableIDs {
        #expect(try text.table(for: id)?.problems == [])
    }
    for document in documents {
        let view = UIView(script: document) { resource in
            resource.table.split(separator: ":").last.flatMap { Int($0) }
                .flatMap { try? text.textIfPresent(for: $0, key: resource.index) }
        }
        #expect(view.missingStrings.isEmpty)
    }
}

// A document that's wrong ends the demo, and only once someone opens the screen that uses it.
@Test(arguments: ["city", "pearos", "stand"]) func everyDocumentReads(folder: String) throws {
    let directory = demoResource(folder)
    let appearance = try Appearance(contentsOf: directory.appendingPathComponent("appearance.xml"))
    let documents = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "uix" }
    #expect(!documents.isEmpty)
    for document in documents {
        let script = try UIScript(contentsOf: document, appearance: appearance)
        #expect(script.ignoredAttributes.isEmpty, "\(document.lastPathComponent)")
    }
}
