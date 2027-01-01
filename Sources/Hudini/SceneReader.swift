import Foundation

/// Reads a document and the scenes its instances place.
///
/// Each document is checked by itself, so an error is about the file it's in. ``SceneSource`` then puts them
/// together.
struct SceneReader {
    private let appearance: Appearance?
    private let loadScene: ((String) throws -> Data)?
    private var scenes: [String: UIScript] = [:]
    // How many scenes are inside each of those read so far, at the deepest.
    private var depths: [String: Int] = [:]
    private var ignoredAttributes: [UIScript.IgnoredAttribute] = []
    private var conversionNotes: [UIScript.ConversionNote] = []

    static func read(_ data: Data, appearance: Appearance?, loadScene: ((String) throws -> Data)?) throws -> UIScript {
        var reader = SceneReader(appearance: appearance, loadScene: loadScene)
        let document = try UIScriptParser.parse(data).inheriting(appearance)
        try document.validate()
        reader.ignoredAttributes = document.ignoredAttributes
        _ = try reader.readScenes(of: document, from: [])
        return try SceneSource(
            document: document, scenes: reader.scenes, appearance: appearance,
            ignoredAttributes: reader.ignoredAttributes, conversionNotes: reader.conversionNotes
        ).assembled(rows: [:])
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

    /// Whether a scene is one of Maxis' files, which says nothing of what can be set from outside, so all of it
    /// can be.
    static func isUIS(_ path: String) -> Bool {
        path.lowercased().hasSuffix(".uis")
    }

    // MARK: Reading

    // Reads what a document places, and returns how deep that goes. It's the last in `chain`, which goes from
    // the outermost scene inward, or the first document when that's empty.
    private mutating func readScenes(of document: UIScript, from chain: [String]) throws -> Int {
        var depth = 0
        for instance in document.instances {
            let path = Self.resolve(instance.scene, from: chain.last)
            depth = max(depth, try readScene(at: path, line: instance.line, from: chain) + 1)
        }
        return depth
    }

    private mutating func readScene(at path: String, line: Int, from chain: [String]) throws -> Int {
        if let start = chain.firstIndex(of: path) {
            throw UIScriptError.recursiveScene(chain[start...] + [path], line: line)
        }
        // One that was read before may have been nearer the document then, and has scenes of its own.
        guard chain.count + (depths[path] ?? 0) < UIScript.Instance.maximumDepth else {
            throw UIScriptError.scenesTooDeep(path, line: line)
        }
        if let depth = depths[path] {
            return depth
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
        let depth = try UIScriptError.located(in: path) {
            var document = try Self.isUIS(path) ? UISReader.read(data) : UIScriptParser.parse(data)
            // A .uis file has a size and what's in it, as a scene does, and its images' paths are for the game to
            // make sense of wherever the file is.
            if !Self.isUIS(path) {
                guard document.role == .scene else {
                    throw UIScriptError.notAScene(path, line: line)
                }
                // An appearance's images are measured from wherever the game keeps it, so only the scene's own move.
                document.resources.images = document.resources.images.mapValues { $0.from(path) }
            }
            let scene = document.inheriting(appearance)
            try scene.validate()
            ignoredAttributes += scene.ignoredAttributes.map { attribute in
                var attribute = attribute
                attribute.scene = path
                return attribute
            }
            conversionNotes += scene.conversionNotes.map { note in
                var note = note
                note.scene = path
                return note
            }
            scenes[path] = scene
            return try readScenes(of: scene, from: chain + [path])
        }
        depths[path] = depth
        return depth
    }
}

private extension UIScriptError {
    /// Says which scene an error is in, unless it's already about one inside it, or about placing this one.
    static func located<Result>(in scene: String, _ read: () throws -> Result) throws -> Result {
        do {
            return try read()
        } catch let error as UIScriptError {
            switch error {
            case .notAScene(scene, line: _), .inScene:
                throw error
            default:
                throw UIScriptError.inScene(scene, error)
            }
        }
    }
}

extension UIScript {
    /// The names of everything in it that an instance can bring: the parts a row adds and takes away.
    var placedNames: [String] {
        controls.map(\.name) + visuals.map(\.name) + boxes.map(\.name) + stacks.map(\.name)
            + scrolls.map(\.name) + forms.map(\.name) + instances.map(\.name) + repeaters.map(\.name)
    }
}

/// A document and the scenes in it as they were read, which are put together again when a game changes the rows
/// of an instance that repeats.
///
/// What's in an instance takes names that begin with the instance's, and a scene's images, strings, and styles are
/// kept under its path, so nothing in one is mistaken for something in another.
final class SceneSource: Sendable {
    private let document: UIScript
    fileprivate let scenes: [String: UIScript]
    fileprivate let appearance: Appearance?
    fileprivate let ignoredAttributes: [UIScript.IgnoredAttribute]
    fileprivate let conversionNotes: [UIScript.ConversionNote]

    fileprivate init(
        document: UIScript,
        scenes: [String: UIScript],
        appearance: Appearance?,
        ignoredAttributes: [UIScript.IgnoredAttribute],
        conversionNotes: [UIScript.ConversionNote]
    ) {
        self.document = document
        self.scenes = scenes
        self.appearance = appearance
        self.ignoredAttributes = ignoredAttributes
        self.conversionNotes = conversionNotes
    }

    /// The document with everything its instances place.
    ///
    /// - Parameter rows: The names of the rows of each instance that repeats, by its whole name.
    /// - Throws: ``UIScriptError``. With rows, only when they make the document too large.
    func assembled(rows: [String: [String]]) throws -> UIScript {
        var assembly = Assembly(source: self, rows: rows)
        var whole = try assembly.assemble(document, at: nil, named: "")
        whole.source = whole.repeaters.isEmpty ? nil : self
        return whole
    }
}

/// One time through putting a document together.
private struct Assembly {
    let source: SceneSource
    let rows: [String: [String]]
    // Each scene with no rows in it, which is the same wherever it's placed.
    private var plainScenes: [String: UIScript] = [:]

    init(source: SceneSource, rows: [String: [String]]) {
        self.source = source
        self.rows = rows
    }

    // `document` with everything its instances place. `path` is the scene's, and `prefix` is what the names in it
    // begin with in the whole document.
    mutating func assemble(_ document: UIScript, at path: String?, named prefix: String) throws -> UIScript {
        let scrollsAround = document.scrollsAround
        let inForms = Set(document.forms.flatMap { $0.controlNames(in: document) })
        var parts = Parts(of: document, appearance: source.appearance)
        for instance in document.instances {
            let scenePath = SceneReader.resolve(instance.scene, from: path)
            let plain = try scene(at: scenePath, named: nil)
            for (element, isNested) in [
                ("Form", inForms.contains(instance.name) && plain.mayHaveForms),
                ("Scroll", scrollsAround[instance.name] != nil && plain.mayHaveScrolls),
            ] where isNested {
                throw UIScriptError.nestedByInstance(element, instance: instance.name, scene: scenePath, line: instance.line)
            }
            let name = prefix + instance.name
            guard instance.repeats else {
                try parts.add(try scene(at: scenePath, named: "\(name)/"), at: scenePath, as: instance)
                continue
            }
            try parts.addRepeater(instance, of: plain, at: scenePath)
            for row in rows[name] ?? [] {
                try parts.addRow(row, of: instance, with: try scene(at: scenePath, named: "\(name)/\(row)/"), at: scenePath)
            }
        }
        var whole = parts.document(ignoredAttributes: source.ignoredAttributes, conversionNotes: source.conversionNotes)
        whole.properties = try path.map(SceneReader.isUIS) == true ? whole.partsAsProperties() : whole.findProperties()
        return whole
    }

    // A scene with everything in it, and the rows it has where it's placed.
    private mutating func scene(at path: String, named prefix: String?) throws -> UIScript {
        let hasRows = prefix.map { prefix in rows.contains { !$0.value.isEmpty && $0.key.hasPrefix(prefix) } } ?? false
        if !hasRows, let scene = plainScenes[path] {
            return scene
        }
        guard let document = source.scenes[path] else {
            // Every one was read before this.
            return UIScript(
                version: 1, requiredFeatures: [], window: UIScript.Window(size: UIScript.Size(width: 1, height: 1), minSize: nil, isResizable: false),
                resources: UIScript.Resources(images: [:], strings: [:]), styles: [:], visuals: [], controls: [], ignoredAttributes: []
            )
        }
        // No instance has a name like this, so it finds no rows.
        let scene = try UIScriptError.located(in: path) { try assemble(document, at: path, named: prefix ?? "//") }
        if !hasRows {
            plainScenes[path] = scene
        }
        return scene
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
    private var repeaters: [UIScript.Repeater] = []
    // What takes the place of each instance that repeats, in the stack or grid it's in.
    private var rows: [String: [String]] = [:]
    private var initialStates: [String: UIScript.InitialState] = [:]
    private var settings: [String: UIScript.Setting]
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
        settings = document.settings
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
        repeaters += scene.repeaters.map { inner in
            var inner = inner
            inner.name = part(inner.name)
            inner.container = part(inner.container)
            return inner
        }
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
        for setting in scene.settings.values {
            let setting = setting.renamed(part(setting.name), image: setting.image.map(resource))
            settings[setting.name.lowercased()] = settings[setting.name.lowercased()] ?? setting
        }
        let firstControl = controls.count
        let firstVisual = visuals.count
        let firstBox = boxes.count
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
            case let .box(index)?: .box(firstBox + index)
            default: nil
            }
            try give(assignment, to: property, at: place)
        }
        guard count <= UIScript.Instance.maximumParts else {
            throw UIScriptError.tooManyParts(line: instance.line)
        }
    }

    /// Adds an instance that repeats, whose rows follow with ``addRow(_:of:with:at:)``.
    mutating func addRepeater(_ instance: UIScript.Instance, of scene: UIScript, at path: String) throws {
        // Tried out with a row that's thrown away, so a mistake shows before there are any, and every image is
        // loaded with the rest.
        var trial = self
        try trial.addRow("row", of: instance, with: scene, at: path)
        (images, strings, fonts, styles) = (trial.images, trial.strings, trial.fonts, trial.styles)
        (scrollBar, addedScenes) = (trial.scrollBar, trial.addedScenes)

        rows[instance.name] = []
        repeaters.append(UIScript.Repeater(
            name: instance.name, scene: path, properties: scene.properties, container: container(of: instance.name),
            mayHaveForms: scene.mayHaveForms, mayHaveScrolls: scene.mayHaveScrolls
        ))
        for assignment in instance.assignments {
            if let property = repeaters.last?.property(named: assignment.property) {
                try give(assignment, to: property, at: nil)
            }
        }
    }

    /// Adds a row of an instance that repeats.
    mutating func addRow(_ row: String, of instance: UIScript.Instance, with scene: UIScript, at path: String) throws {
        var placed = instance
        placed.name = "\(instance.name)/\(row)"
        // Whether they're shown or enabled is the repeating instance's, for all of its rows at once.
        placed.assignments.removeAll { assignment in
            UIScript.Instance.ownPropertyKinds.contains { $0.rawValue == assignment.property }
        }
        rows[instance.name, default: []].append(placed.name)
        try add(scene, at: path, as: placed)
    }

    private func container(of name: String) -> String {
        original.stacks.first { $0.contents.contains(name) }?.name
            ?? original.controls.first { $0.grid?.contents.contains(name) == true }?.name ?? ""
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
        case let (.style, .box(index)?):
            guard styles[value] != nil else {
                throw invalid
            }
            boxes[index].style = value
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
        case (.text, _), (.image, _), (.style, _), (.rows, _):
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
    mutating func document(
        ignoredAttributes: [UIScript.IgnoredAttribute],
        conversionNotes: [UIScript.ConversionNote]
    ) -> UIScript {
        addOwnControls(upTo: original.controls.count)
        if !rows.isEmpty {
            func withRows(_ contents: [String]) -> [String] {
                contents.flatMap { rows[$0] ?? [$0] }
            }
            for index in stacks.indices {
                stacks[index].contents = withRows(stacks[index].contents)
            }
            for index in controls.indices {
                if var grid = controls[index].grid {
                    grid.contents = withRows(grid.contents)
                    controls[index].grid = grid
                }
            }
        }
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
            repeaters: repeaters,
            propertyDeclarations: original.propertyDeclarations,
            initialStates: initialStates,
            sidebar: original.sidebar,
            menus: original.menus,
            settings: settings,
            scrollBar: scrollBar,
            ignoredAttributes: ignoredAttributes,
            conversionNotes: conversionNotes
        )
    }
}

private extension UIScript {
    /// Whether there's a form in it, or would be with rows.
    var mayHaveForms: Bool {
        !forms.isEmpty || repeaters.contains(where: \.mayHaveForms)
    }

    /// Whether there's a scrolling page in it, or would be with rows.
    var mayHaveScrolls: Bool {
        !scrolls.isEmpty || repeaters.contains(where: \.mayHaveScrolls)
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
        var property = self
        property.target = rename(target)
        return property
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
