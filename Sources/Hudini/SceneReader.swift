import Foundation

/// Reads a document and the scenes its instances place, and puts what's in them in the document.
///
/// Each document is checked by itself first, so an error is about the file it's in. What's in an instance then
/// takes names that begin with the instance's, and a scene's images, strings, and styles are kept under its path,
/// so nothing in one is mistaken for something in another.
struct SceneReader {
    private let appearance: Appearance?
    private let loadScene: ((String) throws -> Data)?
    // Each scene read so far, by path, with what its own instances place.
    private var scenes: [String: UIScript] = [:]
    private var ignoredAttributes: [UIScript.IgnoredAttribute] = []

    static func read(_ data: Data, appearance: Appearance?, loadScene: ((String) throws -> Data)?) throws -> UIScript {
        var reader = SceneReader(appearance: appearance, loadScene: loadScene)
        let document = try UIScriptParser.parse(data).inheriting(appearance)
        try document.validate()
        reader.ignoredAttributes = document.ignoredAttributes
        return try reader.place(in: document, from: [])
    }

    private init(appearance: Appearance?, loadScene: ((String) throws -> Data)?) {
        self.appearance = appearance
        self.loadScene = loadScene
    }

    // MARK: Paths

    /// Whether a path starts from the document it's in, rather than from a disk or a site.
    static func isRelative(_ path: String) -> Bool {
        !path.isEmpty && !path.hasPrefix("/") && !path.contains(":") && !path.contains("\\")
    }

    /// A path written in the document at `document`, from where the first document is.
    static func resolve(_ path: String, from document: String?) -> String {
        var parts = document?.split(separator: "/").dropLast().map(String.init) ?? []
        for part in path.split(separator: "/") where part != "." {
            if part == "..", let last = parts.last, last != ".." {
                parts.removeLast()
            } else {
                parts.append(String(part))
            }
        }
        return parts.joined(separator: "/")
    }

    // MARK: Reading

    // The scene at `path`, placed by the last document in `chain`, which goes from the outermost scene inward.
    private mutating func scene(at path: String, line: Int, from chain: [String]) throws -> UIScript {
        if let start = chain.firstIndex(of: path) {
            throw UIScriptError.recursiveScene(chain[start...] + [path], line: line)
        }
        guard chain.count < UIScript.Instance.maximumDepth else {
            throw UIScriptError.scenesTooDeep(path, line: line)
        }
        if let scene = scenes[path] {
            // It was first read from nearer the document, maybe, and has scenes of its own.
            guard chain.count + scene.sceneDepth < UIScript.Instance.maximumDepth else {
                throw UIScriptError.scenesTooDeep(path, line: line)
            }
            return scene
        }
        guard let loadScene else {
            throw UIScriptError.noSceneLoader(scene: path, line: line)
        }
        let data: Data
        do {
            data = try loadScene(path)
        } catch {
            throw UIScriptError.unreadableScene(path, reason: error.localizedDescription, line: line)
        }
        let scene: UIScript
        do {
            var document = try UIScriptParser.parse(data)
            guard document.role == .scene else {
                throw UIScriptError.notAScene(path, line: line)
            }
            // An appearance's images are measured from wherever the game keeps it, so only the scene's own move.
            document.resources.images = document.resources.images.mapValues { $0.from(path) }
            let whole = document.inheriting(appearance)
            try whole.validate()
            ignoredAttributes += whole.ignoredAttributes.map { attribute in
                var attribute = attribute
                attribute.scene = path
                return attribute
            }
            scene = try place(in: whole, from: chain + [path])
        } catch let error as UIScriptError {
            switch error {
            case .notAScene(path, line: _), .inScene:
                throw error
            default:
                throw UIScriptError.inScene(path, error)
            }
        }
        scenes[path] = scene
        return scene
    }

    // MARK: Placing

    // `document` with everything its instances place. It's the last in `chain`, or the first document when
    // that's empty.
    private mutating func place(in document: UIScript, from chain: [String]) throws -> UIScript {
        let scrollsAround = document.scrollsAround
        let inForms = Set(document.forms.flatMap { $0.controlNames(in: document) })
        var parts = Parts(of: document, appearance: appearance)
        for instance in document.instances {
            let path = Self.resolve(instance.scene, from: chain.last)
            let scene = try scene(at: path, line: instance.line, from: chain)
            for (element, isNested) in [
                ("Form", inForms.contains(instance.name) && !scene.forms.isEmpty),
                ("Scroll", scrollsAround[instance.name] != nil && !scene.scrolls.isEmpty),
            ] where isNested {
                throw UIScriptError.nestedByInstance(element, instance: instance.name, scene: path, line: instance.line)
            }
            try parts.add(scene, at: path, as: instance)
            guard parts.count <= UIScript.Instance.maximumParts else {
                throw UIScriptError.tooManyParts(line: instance.line)
            }
        }
        var whole = parts.document(ignoredAttributes: ignoredAttributes)
        whole.properties = try whole.findProperties()
        return whole
    }
}

/// What a document and the scenes in it hold, as they're put together.
private struct Parts {
    private let original: UIScript
    private let appearance: Appearance?
    private var images: [String: UIScript.ImageResource]
    private var strings: [String: UIScript.StringResource]
    private var fonts: [String: UIScript.FontResource]
    private var styles: [String: UIScript.Style]
    private var visuals: [UIScript.Visual]
    private var boxes: [UIScript.Box]
    private var controls: [UIScript.Control] = []
    private var forms: [UIScript.Form]
    private var stacks: [UIScript.Stack]
    private var scrolls: [UIScript.Scroll]
    private var instances: [UIScript.Instance] = []
    private var initialStates: [String: UIScript.InitialState] = [:]
    private var scrollBar: Appearance.ScrollBar?
    // How many of the document's own controls have been added, each in its place among the scenes'.
    private var ownControls = 0
    private var addedScenes: Set<String> = []

    init(of document: UIScript, appearance: Appearance?) {
        original = document
        self.appearance = appearance
        images = document.resources.images
        strings = document.resources.strings
        fonts = document.resources.fonts
        styles = document.styles
        visuals = document.visuals
        boxes = document.boxes
        forms = document.forms
        stacks = document.stacks
        scrolls = document.scrolls
        scrollBar = document.scrollBar
    }

    var count: Int {
        controls.count + visuals.count + boxes.count + forms.count + stacks.count + scrolls.count + instances.count
    }

    /// Adds what's in a scene, in the place of one of the document's own instances, with the values the
    /// document gives its properties. They come in document order.
    mutating func add(_ scene: UIScript, at path: String, as instance: UIScript.Instance) throws {
        addOwnControls(upTo: instance.place)
        // A resource of a scene inside this one is already under that one's path.
        func resource(_ name: String) -> String {
            name.contains("/") ? name : "\(path)/\(name)"
        }
        func part(_ name: String) -> String {
            "\(instance.name)/\(name)"
        }
        if addedScenes.insert(path).inserted {
            addResources(of: scene, as: resource)
        }

        var placed = instance
        placed.scene = path
        placed.size = scene.window.size
        placed.minSize = scene.window.minSize
        placed.contents = scene.outermostNames.map(part)
        placed.properties = scene.properties.map { $0.renamingTarget(part) }
        placed.place = controls.count
        instances.append(placed)
        instances += scene.instances.map { inner in
            var inner = inner
            inner.name = part(inner.name)
            inner.contents = inner.contents.map(part)
            inner.properties = inner.properties.map { $0.renamingTarget(part) }
            inner.place += controls.count
            return inner
        }
        for (name, state) in scene.initialStates {
            initialStates[part(name)] = state
        }
        let firstControl = controls.count
        let firstVisual = visuals.count
        controls += scene.controls.map { control in
            var control = control
            control.name = part(control.name)
            control.style = control.style.map(resource)
            control.text = control.text.map { $0.renamingString(resource) }
            control.placeholder = control.placeholder.map { $0.renamingString(resource) }
            control.image = control.image.map(resource)
            control.checkedImage = control.checkedImage.map(resource)
            control.tooltip = control.tooltip.map(resource)
            if var grid = control.grid {
                grid.contents = grid.contents.map(part)
                control.grid = grid
            }
            return control
        }
        visuals += scene.visuals.map { visual in
            var visual = visual
            visual.name = part(visual.name)
            visual.image = visual.image.map(resource)
            return visual
        }
        boxes += scene.boxes.map { box in
            var box = box
            box.name = part(box.name)
            box.style = box.style.map(resource)
            box.around = box.around.map(part)
            return box
        }
        forms += scene.forms.map { form in
            var form = form
            form.name = part(form.name)
            form.submit = form.submit.map(part)
            form.contents = form.contents.map(part)
            return form
        }
        stacks += scene.stacks.map { stack in
            var stack = stack
            stack.name = part(stack.name)
            stack.contents = stack.contents.map(part)
            return stack
        }
        scrolls += scene.scrolls.map { scroll in
            var scroll = scroll
            scroll.name = part(scroll.name)
            scroll.contents = scroll.contents.map(part)
            return scroll
        }

        for assignment in instance.assignments {
            guard let property = placed.property(named: assignment.property) else {
                throw UIScriptError.unknownProperty(assignment.property, scene: path, line: assignment.line)
            }
            // Found by its place in the scene, rather than by searching the whole document for each.
            let place: UIScript.Place? = switch scene.places[String(property.target.dropFirst(instance.name.count + 1))] {
            case let .control(index)?: .control(firstControl + index)
            case let .visual(index)?: .visual(firstVisual + index)
            default: nil
            }
            try give(assignment, to: property, at: place)
        }
    }

    // What a document gives is in its own terms, so a string, image, or style is one of its own.
    private mutating func give(
        _ assignment: UIScript.PropertyAssignment,
        to property: UIScript.Property,
        at place: UIScript.Place?
    ) throws {
        if property.kind == .text, case let .control(index)? = place {
            if case let .string(name) = assignment.value, strings[name] == nil {
                throw UIScriptError.unknownReference(owner: property.target, property: property.name, reference: name)
            }
            controls[index].text = assignment.value
            return
        }
        let written = switch assignment.value {
        case let .literal(value), let .string(value): value
        }
        let invalid = UIScriptError.invalidPropertyValue(
            property: property.name, value: written, kind: property.kind, line: assignment.line
        )
        guard case let .literal(value) = assignment.value else {
            throw invalid
        }
        func flag() throws -> Bool {
            guard let flag = Bool(value) else {
                throw invalid
            }
            return flag
        }
        switch (property.kind, place) {
        case let (.image, place?):
            guard let image = images[value] ?? appearance?.images[value] else {
                throw invalid
            }
            images[value] = image
            switch place {
            case let .control(index): controls[index].image = value
            case let .visual(index): visuals[index].image = value
            default: break
            }
        case let (.style, .control(index)?):
            guard styles[value] != nil else {
                throw invalid
            }
            controls[index].style = value
        case (.value, _):
            guard let number = Float(value), number.isFinite else {
                throw invalid
            }
            initialStates[property.target, default: .init()].value = number
        case (.shown, _):
            initialStates[property.target, default: .init()].isShown = try flag()
        case (.enabled, _):
            initialStates[property.target, default: .init()].isEnabled = try flag()
        case (.selected, _):
            initialStates[property.target, default: .init()].isSelected = try flag()
        case (.text, _), (.image, _), (.style, _):
            throw invalid
        }
    }

    private mutating func addResources(of scene: UIScript, as resource: (String) -> String) {
        for (name, image) in scene.resources.images {
            images[resource(name)] = image
        }
        for (name, string) in scene.resources.strings {
            strings[resource(name)] = string
        }
        for (name, style) in scene.styles {
            styles[resource(name)] = style
        }
        fonts.merge(scene.resources.fonts) { own, _ in own }
        // The document has none when only a scene in it has something to scroll.
        scrollBar = scrollBar ?? scene.scrollBar?.renamingImages(resource)
    }

    private mutating func addOwnControls(upTo end: Int) {
        controls += original.controls[ownControls..<end]
        ownControls = end
    }

    /// The document with everything added to it.
    mutating func document(ignoredAttributes: [UIScript.IgnoredAttribute]) -> UIScript {
        addOwnControls(upTo: original.controls.count)
        return UIScript(
            version: original.version,
            requiredFeatures: original.requiredFeatures,
            window: original.window,
            role: original.role,
            resources: UIScript.Resources(images: images, strings: strings, fonts: fonts),
            styles: styles,
            visuals: visuals,
            boxes: boxes,
            controls: controls,
            toolbarItems: original.toolbarItems,
            titleField: original.titleField,
            tabs: original.tabs,
            forms: forms,
            stacks: stacks,
            scrolls: scrolls,
            instances: instances,
            propertyDeclarations: original.propertyDeclarations,
            initialStates: initialStates,
            sidebar: original.sidebar,
            menus: original.menus,
            settings: original.settings,
            scrollBar: scrollBar,
            ignoredAttributes: ignoredAttributes,
            conversionNotes: original.conversionNotes
        )
    }
}

private extension UIScript {
    /// How many scenes are inside this one, at the deepest.
    var sceneDepth: Int {
        instances.map { $0.name.count { $0 == "/" } + 1 }.max() ?? 0
    }

    /// The names of everything that's in no container.
    var outermostNames: [String] {
        let contained = Set(containers.values.flatMap(\.contents))
        let names = boxes.map(\.name) + visuals.map(\.name) + controls.map(\.name) + stacks.map(\.name)
            + forms.map(\.name) + scrolls.map(\.name) + instances.map(\.name)
        return names.filter { !contained.contains($0) }
    }
}

private extension UIScript.Property {
    func renamingTarget(_ rename: (String) -> String) -> UIScript.Property {
        UIScript.Property(name: name, kind: kind, target: rename(target))
    }
}

private extension UIScript.Text {
    func renamingString(_ rename: (String) -> String) -> UIScript.Text {
        switch self {
        case .literal: self
        case let .string(name): .string(rename(name))
        }
    }
}

private extension UIScript.ImageResource {
    /// This image with its path from where the first document is, rather than from the scene at `scene`.
    func from(_ scene: String) -> UIScript.ImageResource {
        guard let path, SceneReader.isRelative(path) else {
            return self
        }
        return UIScript.ImageResource(path: SceneReader.resolve(path, from: scene), assetID: assetID, stateCount: stateCount)
    }
}

private extension Appearance.ScrollBar {
    func renamingImages(_ rename: (String) -> String) -> Appearance.ScrollBar {
        Appearance.ScrollBar(
            width: width, up: up.map(rename), down: down.map(rename), thumb: thumb.map(rename), thumbCap: thumbCap,
            track: track.map(rename), slider: slider.map(rename)
        )
    }
}
