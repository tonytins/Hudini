import Raylib

/// A value a game gives a property of a placed scene, with ``UIView/setProperty(_:of:to:)``.
///
/// Most can be written plainly, such as `"Mail"`, `0.5`, or `true`.
public enum PropertyValue: Sendable {
    /// Words, or a style's name.
    case text(String)
    /// A slider's or progress bar's value.
    case number(Float)
    /// Whether something shows, can be used, or is selected.
    case flag(Bool)
    /// A picture the game supplies, which it still owns, or `nil` for the document's.
    case picture(Texture2D?)
}

extension PropertyValue: ExpressibleByStringInterpolation, ExpressibleByFloatLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByBooleanLiteral {
    /// Creates words, or a style's name.
    public init(stringLiteral value: String) {
        self = .text(value)
    }

    /// Creates a number.
    public init(floatLiteral value: Float) {
        self = .number(value)
    }

    /// Creates a number.
    public init(integerLiteral value: Int) {
        self = .number(Float(value))
    }

    /// Creates an answer to whether something shows, can be used, or is selected.
    public init(booleanLiteral value: Bool) {
        self = .flag(value)
    }
}

extension PropertyValue: Equatable {
    /// Whether two values are the same. Pictures are when they're the same texture.
    public static func == (left: PropertyValue, right: PropertyValue) -> Bool {
        switch (left, right) {
        case let (.text(left), .text(right)): left == right
        case let (.number(left), .number(right)): left == right
        case let (.flag(left), .flag(right)): left == right
        case let (.picture(left), .picture(right)): left?.id == right?.id
        default: false
        }
    }
}

extension UIView {
    /// Gives a property of a placed scene a value, such as a dock icon's title.
    ///
    /// This is cheap enough to call every frame, and reports no event. The value has to suit the property:
    ///
    /// | Property changes | Value |
    /// | --- | --- |
    /// | `text` | ``PropertyValue/text(_:)`` |
    /// | `image` | ``PropertyValue/picture(_:)``, shown as ``setImage(_:named:)`` does |
    /// | `style` | ``PropertyValue/text(_:)``, with the name of a style of this document's or its appearance's |
    /// | `value` | ``PropertyValue/number(_:)``, kept in the control's range |
    /// | `shown`, `enabled`, `selected` | ``PropertyValue/flag(_:)`` |
    ///
    /// Every instance has `shown` and `enabled`, which do what ``setHidden(_:named:)`` and
    /// ``setDisabled(_:named:)`` do with its name.
    ///
    /// - Parameters:
    ///   - property: The property's name, as the scene declares it.
    ///   - instance: The instance's name.
    ///   - value: The new value.
    /// - Returns: Whether the instance has the property and the value suits it. When not, nothing changes.
    @discardableResult
    public func setProperty(_ property: String, of instance: String, to value: PropertyValue) -> Bool {
        guard let property = reachableProperty(property, of: instance) else {
            return false
        }
        let target = property.target
        switch (property.kind, value) {
        case let (.text, .text(text)):
            changeText(text, of: target)
        case let (.image, .picture(picture)):
            changePicture(picture, of: target)
        case let (.style, .text(style)):
            return changeStyle(style, of: target)
        case let (.value, .number(number)) where number.isFinite:
            changeValue(number, of: target)
        case let (.shown, .flag(isShown)):
            changeHidden(!isShown, of: target)
        case let (.enabled, .flag(isEnabled)):
            changeDisabled(!isEnabled, of: target)
        case let (.selected, .flag(isSelected)):
            changeSelected(isSelected, of: target)
        default:
            return false
        }
        return true
    }

    /// Returns what a property of a placed scene is now, including what the player typed, chose, or moved.
    ///
    /// - Parameters:
    ///   - property: The property's name, as the scene declares it.
    ///   - instance: The instance's name.
    /// - Returns: The value, or `nil` when the instance has no such property or nothing has given it a value. An
    ///   image is the picture a game gave it, and a secure text field's words are the real ones, so take care
    ///   where they're written.
    public func property(_ property: String, of instance: String) -> PropertyValue? {
        guard let property = reachableProperty(property, of: instance) else {
            return nil
        }
        let target = property.target
        return switch property.kind {
        case .text: shownText(of: target).map(PropertyValue.text)
        case .image: picture(named: target).map(PropertyValue.picture)
        case .style: script.control(named: target).flatMap(styleName).map(PropertyValue.text)
        case .value: values[target].map(PropertyValue.number)
        case .shown: .flag(!hiddenNames.contains(target))
        case .enabled: .flag(!disabledNames.contains(target))
        case .selected: .flag(selectedNames.contains(target))
        }
    }

    // A property of an instance the game placed. One inside another is that one's business.
    private func reachableProperty(_ property: String, of instance: String) -> UIScript.Property? {
        isOutOfReach(instance) ? nil : script.instance(named: instance)?.property(named: property)
    }
}
