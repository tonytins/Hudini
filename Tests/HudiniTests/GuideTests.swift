import Foundation
import Testing
@testable import Hudini

// The guides' Swift is compiled from Snippets. Their XML is read here, so an example that Hudini refuses,
// or an attribute it ignores, doesn't reach a reader.

nonisolated private let guides: [URL] = {
    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Hudini/Hudini.docc/Articles")
    let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    return files.filter { $0.pathExtension == "md" }.sorted { $0.path < $1.path }
}()

nonisolated private func xmlExamples(in text: String) -> [String] {
    text.components(separatedBy: "```xml\n").dropFirst().compactMap { $0.components(separatedBy: "\n```").first }
}

// A scene that an example places: one of the snippets' documents, or the Sims demo's.
nonisolated private func sceneInTheRepository(path: String) throws -> Data {
    let places = ["Snippets/Documents", "Demo/Sources/hudini-demo/Resources"].map {
        repository.appendingPathComponent($0).appendingPathComponent(path)
    }
    let found = places.first { FileManager.default.fileExists(atPath: $0.path) }
    return try Data(contentsOf: found ?? places[0])
}

@Test func theGuidesHaveXMLExamples() throws {
    let count = try guides.map { xmlExamples(in: try String(contentsOf: $0, encoding: .utf8)).count }.reduce(0, +)
    #expect(count > 0)
}

@Test(arguments: guides)
func hudiniReadsEveryXMLExample(in guide: URL) throws {
    for example in xmlExamples(in: try String(contentsOf: guide, encoding: .utf8)) {
        if example.hasPrefix("<Appearance") {
            let appearance = try Appearance(data: Data(example.utf8))
            #expect(appearance.ignoredAttributes.isEmpty, "\(example)")
            continue
        }
        // A piece of a document is read in a window of its own.
        let document = example.hasPrefix("<UIScript")
            ? example
            : "<UIScript version=\"1\"><Window width=\"640\" height=\"480\"/>\(example)</UIScript>"
        let script = try UIScript(data: Data(document.utf8), loadScene: sceneInTheRepository)
        // What a scene ignores is for that scene's own checks.
        #expect(script.ignoredAttributes.allSatisfy { $0.scene != nil }, "\(example)")
    }
}

// A code box on the site is 76 characters wide on a laptop, and the rest of a line is out of sight.
@Test(arguments: guides)
func theCodeInAGuideFitsItsPage(in guide: URL) throws {
    var isCode = false
    for line in try String(contentsOf: guide, encoding: .utf8).components(separatedBy: "\n") {
        if line.hasPrefix("```") {
            isCode.toggle()
        } else if isCode, !line.contains("https://") {
            #expect(line.count <= 76, "\(line)")
        }
    }
}

@Test func theCodeInSnippetsFitsItsPage() throws {
    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Snippets")
    let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        .filter { $0.pathExtension == "swift" }
    #expect(!files.isEmpty)
    for file in files {
        var slice: String?
        var lines: [String] = []
        func checkSlice() {
            let indent = lines.filter { !$0.allSatisfy(\.isWhitespace) }.map { $0.prefix { $0 == " " }.count }.min() ?? 0
            for line in lines {
                #expect(line.count - indent <= 76, "\(file.lastPathComponent), \(slice ?? ""): \(line)")
            }
            lines = []
        }
        for line in try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n") {
            let words = line.trimmingCharacters(in: .whitespaces)
            guard words.hasPrefix("// snippet.") else {
                if slice != nil {
                    lines.append(line)
                }
                continue
            }
            let name = String(words.dropFirst("// snippet.".count))
            checkSlice()
            // DocC keeps a slice going through hidden code, which then ends up on the page.
            #expect(name != "hide" || slice == nil, "\(file.lastPathComponent) hides code inside \(slice ?? "")")
            slice = ["end", "hide", "show"].contains(name) ? nil : name
        }
        checkSlice()
    }
}

// Scripts/build-tutorial.sh compiles the tutorial's Swift, but nothing there reads its documents.
nonisolated private let tutorialCode: [URL] = {
    let folder = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Sources/Hudini/Hudini.docc/Tutorials/Code")
    let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    return files.sorted { $0.path < $1.path }
}()

@Test func hudiniReadsEveryDocumentInTheTutorial() throws {
    let looks = tutorialCode.filter { $0.pathExtension == "xml" }
    let documents = tutorialCode.filter { $0.pathExtension == "uix" }
    #expect(!documents.isEmpty)
    for url in looks {
        let look = try Appearance(contentsOf: url)
        #expect(look.ignoredAttributes.isEmpty, "\(url.lastPathComponent)")
    }
    let finished = try Appearance(contentsOf: #require(looks.last))
    for url in documents {
        // A step before the look has to work without it.
        let look = url.lastPathComponent.hasPrefix("look-") ? finished : nil
        let script = try UIScript(contentsOf: url, appearance: look)
        #expect(script.ignoredAttributes.isEmpty, "\(url.lastPathComponent)")
    }
}

@Test func theTutorialsCodeFitsItsPage() throws {
    #expect(!tutorialCode.isEmpty)
    for url in tutorialCode {
        for line in try String(contentsOf: url, encoding: .utf8).components(separatedBy: "\n")
        where !line.contains("https://") {
            #expect(line.count <= 76, "\(url.lastPathComponent): \(line)")
        }
    }
}

nonisolated private let repository = URL(fileURLWithPath: #filePath)
    .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

// A sample's page shows pieces of code that something else compiles, so each has to still be in there.
@Test func aSamplesCodeIsInItsFiles() throws {
    func trimmed(_ text: String) -> String {
        text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: "\n")
    }
    let samples = guides.filter { $0.lastPathComponent.hasPrefix("Sample-") }
    #expect(!samples.isEmpty)
    for page in samples {
        let text = try String(contentsOf: page, encoding: .utf8)
        let files = linkedFiles(in: text).filter { !$0.hasDirectoryPath }
        let sources = try files.map { trimmed(try String(contentsOf: $0, encoding: .utf8)) }
        for language in ["swift", "xml"] {
            for block in text.components(separatedBy: "```\(language)\n").dropFirst() {
                let code = trimmed(block.components(separatedBy: "\n```")[0])
                #expect(sources.contains { $0.contains(code) }, "\(page.lastPathComponent) shows code its files don't have: \(code)")
            }
        }
    }
}

@Test(arguments: guides)
func aGuidesLinksToTheRepositoryLeadSomewhere(in guide: URL) throws {
    for file in linkedFiles(in: try String(contentsOf: guide, encoding: .utf8)) {
        #expect(FileManager.default.fileExists(atPath: file.path), "\(file.path)")
    }
}

// DocC can't show a file that isn't Swift, so a guide has a copy of the document its program reads.
@Test func aGuideShowsEveryDocumentItsProgramReads() throws {
    let folder = repository.appendingPathComponent("Snippets/Documents")
    let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        .filter { ["uix", "xml"].contains($0.pathExtension) }
    #expect(!files.isEmpty)
    let examples = try guides.flatMap { xmlExamples(in: try String(contentsOf: $0, encoding: .utf8)) }
    for file in files {
        let document = try String(contentsOf: file, encoding: .utf8).trimmingCharacters(in: .newlines)
        #expect(examples.contains(document), "No guide shows \(file.lastPathComponent) as it is now.")
    }
}

/// The files and folders of this repository that a page links to on GitHub.
nonisolated private func linkedFiles(in text: String) -> [URL] {
    ["blob", "tree"].flatMap { kind in
        text.components(separatedBy: "github.com/tonytins/Hudini/\(kind)/main/").dropFirst().map { rest in
            repository.appendingPathComponent(String(rest.prefix { !")\"#> \n".contains($0) }), isDirectory: kind == "tree")
        }
    }
}
