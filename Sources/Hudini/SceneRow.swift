/// A row of an instance that repeats, which places its scene once more.
///
/// The name is the game's own, such as a save's file name. It's how a row that moves keeps what the player typed
/// in it, so give a row the same one each time rather than its number.
public struct SceneRow: Sendable, Equatable {
    /// What tells the row from the others. It can't be empty or have a `/`, and what's in the row has names that
    /// begin with it, such as `apps/mail/icon`.
    public var name: String

    /// The values of its scene's properties, by their names, or of `shown` or `enabled`. One that's left out
    /// stays as it is, and in a new row it's what the document says.
    public var values: [String: PropertyValue]

    /// Creates a row. Each parameter sets the property of the same name.
    ///
    /// - Parameters:
    ///   - name: What tells the row from the others.
    ///   - values: The values of its scene's properties.
    public init(name: String, values: [String: PropertyValue] = [:]) {
        self.name = name
        self.values = values
    }
}

extension UIView {
    /// Gives an instance that repeats its rows, and places its scene once for each, in order.
    ///
    /// Call it whenever the rows change, or every frame. A row that was there before, by its name, keeps its
    /// focus, scrolling, and what the player typed, wherever it moves to, unless its values say otherwise. One
    /// that's gone is forgotten. It reports no event.
    ///
    /// Hiding or disabling `instance` covers every row, and the name of one, such as `apps/mail`, works wherever an
    /// instance's does.
    ///
    /// - Parameters:
    ///   - rows: The rows, in the order the stack or grid places them.
    ///   - instance: The repeating instance's name.
    /// - Returns: Whether they were shown. Nothing changes when the instance doesn't repeat, two rows have the
    ///   same name, a name is empty or has a `/`, a value doesn't suit its property, or the document would have
    ///   more than ``UIScript/Instance/maximumParts`` parts.
    @discardableResult
    public func setRows(_ rows: [SceneRow], of instance: String) -> Bool {
        setProperty(UIScript.Property.Kind.rows.rawValue, of: instance, to: .rows(rows))
    }

    func suit(_ rows: [SceneRow], _ properties: [UIScript.Property]) -> Bool {
        var names: Set<String> = []
        return rows.allSatisfy { row in
            !row.name.isEmpty && !row.name.contains("/") && names.insert(row.name).inserted
                && row.values.allSatisfy { name, value in
                    Self.property(named: name, in: properties).map { suits(value, $0) } ?? false
                }
        }
    }

    // The names come first, with those of rows within rows, so the document is put together once.
    func changeRows(_ rows: [SceneRow], of repeater: String, with properties: [UIScript.Property]) -> Bool {
        var names = rowNames
        Self.collect(rows, of: repeater, with: properties, into: &names)
        guard showRows(names) else {
            return false
        }
        for row in rows {
            for (name, value) in row.values {
                if let property = Self.property(named: name, in: properties) {
                    _ = change(property, of: Self.target(of: property, in: "\(repeater)/\(row.name)"), to: value)
                }
            }
        }
        return true
    }

    func currentRows(of repeater: String, with properties: [UIScript.Property]) -> [SceneRow] {
        (rowNames[repeater] ?? []).map { row in
            var values: [String: PropertyValue] = [:]
            for property in properties + Self.ownProperties {
                values[property.name] = value(of: property, on: Self.target(of: property, in: "\(repeater)/\(row)"))
            }
            return SceneRow(name: row, values: values)
        }
    }

    private static func collect(
        _ rows: [SceneRow],
        of repeater: String,
        with properties: [UIScript.Property],
        into names: inout [String: [String]]
    ) {
        let kept = Set(rows.map(\.name))
        for row in names[repeater] ?? [] where !kept.contains(row) {
            names = names.filter { !$0.key.hasPrefix("\(repeater)/\(row)/") }
        }
        names[repeater] = rows.isEmpty ? nil : rows.map(\.name)
        for row in rows {
            for (name, value) in row.values {
                if case let .rows(inner) = value, let property = property(named: name, in: properties) {
                    let target = target(of: property, in: "\(repeater)/\(row.name)")
                    collect(inner, of: target, with: property.rowProperties, into: &names)
                }
            }
        }
    }

    // What every row has without its scene declaring it. They change the row itself, so they have no target.
    private static let ownProperties = UIScript.Instance.ownPropertyKinds.map {
        UIScript.Property(name: $0.rawValue, kind: $0, target: "")
    }

    private static func property(named name: String, in properties: [UIScript.Property]) -> UIScript.Property? {
        properties.first { $0.name == name } ?? ownProperties.first { $0.name == name }
    }

    private static func target(of property: UIScript.Property, in row: String) -> String {
        property.target.isEmpty ? row : "\(row)/\(property.target)"
    }
}
