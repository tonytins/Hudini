extension UIScript {
    /// Something a scene lets whoever places it change, which a `<Property>` declares.
    ///
    /// A document gives one a value with `<Set>`, and a game with
    /// ``UIView/setProperty(_:of:to:)``. What a property changes in the scene is the scene's business.
    public struct Property: Sendable, Equatable {
        /// What a property changes, which decides the kind of value it takes.
        public enum Kind: String, CaseIterable, Sendable {
            /// The words of a text, formatted text, button, checkbox, text field, or text area.
            case text
            /// The picture of a button or visual.
            case image
            /// A control's style, by name.
            case style
            /// The value of a slider or progress bar.
            case value
            /// Whether something shows.
            case shown
            /// Whether a button, checkbox, popup, or slider can be used.
            case enabled
            /// Whether a button is selected or a checkbox is checked.
            case selected
        }

        /// The name whoever places the scene uses.
        public let name: String

        /// What it changes.
        public let kind: Kind

        // What it changes it on, by its name in the document that was read.
        var target: String
    }

    /// A `<Property>` as it's written, until what it names is known.
    struct PropertyDeclaration: Sendable {
        let name: String
        let sets: String
        let line: Int
    }

    /// A `<Set>` as it's written: a value for a property of an instance.
    struct PropertyAssignment: Sendable {
        let property: String
        let value: Text
        let line: Int
    }

    /// How something starts, when a `<Set>` says so and nothing else in the document can.
    struct InitialState: Sendable {
        var isShown: Bool?
        var isEnabled: Bool?
        var isSelected: Bool?
        var value: Float?
    }

    /// The document's properties with what each one changes found, through its instances' own.
    ///
    /// - Throws: ``UIScriptError`` for a name that's taken or kept, or something that isn't there to change.
    func findProperties() throws -> [Property] {
        var names: Set<String> = []
        return try propertyDeclarations.map { declaration in
            let name = declaration.name
            guard !name.contains("."), !Instance.ownPropertyKinds.contains(where: { $0.rawValue == name }) else {
                throw UIScriptError.invalidPropertyName(name, line: declaration.line)
            }
            guard names.insert(name).inserted else {
                throw UIScriptError.duplicateName(name)
            }
            guard let found = property(at: declaration.sets) else {
                throw UIScriptError.invalidPropertyTarget(property: name, sets: declaration.sets, line: declaration.line)
            }
            return Property(name: name, kind: found.kind, target: found.target)
        }
    }

    // What `caption.text` is, or `badge.title` for a property of an instance.
    private func property(at path: String) -> (kind: Property.Kind, target: String)? {
        // A name with a `/` is inside an instance, where only its own properties reach.
        guard let dot = path.lastIndex(of: "."), !path.contains("/") else {
            return nil
        }
        let (owner, part) = (String(path[..<dot]), String(path[path.index(after: dot)...]))
        if let instance = instance(named: owner) {
            return instance.property(named: part).map { ($0.kind, $0.target) }
        }
        guard let kind = Property.Kind(rawValue: part), has(kind, on: owner) else {
            return nil
        }
        return (kind, owner)
    }

    private func has(_ kind: Property.Kind, on name: String) -> Bool {
        let type = control(named: name)?.type
        return switch kind {
        case .text: type.map { [.text, .formattedText, .button, .checkbox, .textField, .textArea].contains($0) } ?? false
        case .image: type == .button || visual(named: name) != nil
        case .style: type != nil && type != .region && type != .grid
        case .value: type == .slider || type == .progressBar
        case .shown: frame(named: name) != nil || forms.contains { $0.name == name }
        case .enabled: type.map { [.button, .checkbox, .popup, .slider].contains($0) } ?? false
        case .selected: type == .button || type == .checkbox
        }
    }
}

extension UIScript.Instance {
    /// What every instance has without its scene declaring it. They change the instance itself.
    static let ownPropertyKinds: [UIScript.Property.Kind] = [.shown, .enabled]

    /// A property of the scene's, or `shown` or `enabled`, which every instance has.
    func property(named name: String) -> UIScript.Property? {
        properties.first { $0.name == name }
            ?? Self.ownPropertyKinds.first { $0.rawValue == name }.map { .init(name: name, kind: $0, target: self.name) }
    }
}

extension UIScript.Property.Kind {
    /// What a `<Set>` gives one, for an error.
    var valueDescription: String {
        switch self {
        case .text: "words"
        case .image: "the name of an image in this document or its appearance"
        case .style: "the name of a style in this document or its appearance"
        case .value: "a number"
        case .shown, .enabled, .selected: "'true' or 'false'"
        }
    }
}
