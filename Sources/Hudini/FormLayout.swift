import Raylib

/// A control that can be positioned by a ``FormLayout``.
@MainActor
public protocol FormLayoutControl: AnyObject {
    /// The control's default height in a form.
    var formHeight: Float { get }

    /// The control's most recently assigned bounds.
    var bounds: Rectangle { get }

    /// Assigns the bounds calculated by a form.
    func place(in bounds: Rectangle)
}

/// Calculates label and control positions for a vertically stacked form.
@MainActor
public final class FormLayout {

    private let descriptions: [Field]
    private let horizontalInset: Float
    private let topInset: Float
    private let labelSpacing: Float
    private let fieldSpacing: Float
    private let footerHeight: Float
    private let bottomInset: Float
    /// The theme whose `label` size the labels get room for. Setting it lays the form out again on
    /// the next ``layout(in:)``. A form doesn't own its controls, so set their themes too.
    public var theme: InterfaceTheme {
        didSet {
            lastBounds = nil
        }
    }

    // The heights the form was last laid out with, since a control's height can follow its theme.
    private var lastHeights: [Float] = []
    private var lastBounds: Rectangle?

    /// A labeled control's height in the form.
    @MainActor
    public struct Field {
        /// The text drawn above the control.
        public let label: String

        /// The control the form places.
        public let control: any FormLayoutControl

        private let customHeight: Float?

        /// The control's height: the one given when creating the field, or the control's form
        /// height, which can change with the control's theme.
        public var height: Float {
            customHeight ?? control.formHeight
        }

        /// Creates a field using the control's default form height.
        ///
        /// - Parameters:
        ///   - label: The text drawn above the control.
        ///   - control: The control the form places.
        public init(label: String, control: any FormLayoutControl) {
            precondition(control.formHeight > 0, "control formHeight must be positive")
            self.label = label
            self.control = control
            customHeight = nil
        }

        /// Creates a field with a custom control height.
        ///
        /// - Parameters:
        ///   - label: The text drawn above the control.
        ///   - control: The control the form places.
        ///   - height: The control's height. Must be positive.
        public init(label: String, control: any FormLayoutControl, height: Float) {
            precondition(height > 0, "height must be positive")
            self.label = label
            self.control = control
            customHeight = height
        }
    }

    /// The calculated positions for one label and its control.
    public struct FieldFrames {
        /// The field's label.
        public let label: String

        /// The label's top-left corner.
        public let labelPosition: Vector2

        /// Where the control sits.
        public let controlBounds: Rectangle
    }

    /// The fields in the same order as their descriptions.
    public private(set) var fields: [FieldFrames] = []

    /// The lower-right corner where a ``ButtonRow`` can be drawn.
    public private(set) var buttonRowCorner = Vector2.zero

    /// Creates a form layout with fixed spacing. Every inset and spacing must not be negative.
    ///
    /// - Parameters:
    ///   - descriptions: The fields, top to bottom.
    ///   - horizontalInset: The room on each side of the labels and controls.
    ///   - topInset: The room above the first label.
    ///   - labelSpacing: The room between a label and its control.
    ///   - fieldSpacing: The room between a control and the next field's label.
    ///   - footerHeight: Room reserved below the fields for buttons or other actions.
    ///   - bottomInset: The room below ``buttonRowCorner``.
    ///   - theme: The theme whose `label` size each label gets room for.
    public init(
        fields descriptions: [Field],
        horizontalInset: Float = 10,
        topInset: Float = 12,
        labelSpacing: Float = 4,
        fieldSpacing: Float = 8,
        footerHeight: Float = 0,
        bottomInset: Float = 10,
        theme: InterfaceTheme = .standard
    ) {
        precondition(horizontalInset >= 0, "horizontalInset must not be negative")
        precondition(topInset >= 0, "topInset must not be negative")
        precondition(labelSpacing >= 0, "labelSpacing must not be negative")
        precondition(fieldSpacing >= 0, "fieldSpacing must not be negative")
        precondition(footerHeight >= 0, "footerHeight must not be negative")
        precondition(bottomInset >= 0, "bottomInset must not be negative")

        self.descriptions = descriptions
        self.horizontalInset = horizontalInset
        self.topInset = topInset
        self.labelSpacing = labelSpacing
        self.fieldSpacing = fieldSpacing
        self.footerHeight = footerHeight
        self.bottomInset = bottomInset
        self.theme = theme
        fields.reserveCapacity(descriptions.count)
    }

    /// Calculates field positions before `fields` or `drawLabels` are used.
    ///
    /// Repeated calls with unchanged bounds and control heights do not recalculate the layout.
    /// Bounds too small for the form, such as a window the player shrank, leave controls narrow or
    /// overlapping the footer rather than failing.
    public func layout(in bounds: Rectangle) {
        let heights = descriptions.map(\.height)
        if lastBounds == bounds, lastHeights == heights {
            for (description, field) in zip(descriptions, fields) {
                description.control.place(in: field.controlBounds)
            }
            return
        }
        var top = bounds.y + topInset
        fields.removeAll(keepingCapacity: true)

        for description in descriptions {
            let labelPosition = Vector2(x: bounds.x + horizontalInset, y: top)
            let controlY = top + Float(theme.textSizes.label + 2) + labelSpacing
            let controlBounds = Rectangle(
                x: bounds.x + horizontalInset,
                y: controlY,
                width: max(0, bounds.width - (horizontalInset * 2)),
                height: description.height
            )
            description.control.place(in: controlBounds)
            fields.append(FieldFrames(
                label: description.label,
                labelPosition: labelPosition,
                controlBounds: controlBounds
            ))
            top = controlY + description.height + fieldSpacing
        }

        buttonRowCorner = Vector2(
            x: bounds.x + bounds.width - horizontalInset,
            y: bounds.y + bounds.height - bottomInset
        )
        lastBounds = bounds
        lastHeights = heights
    }

    /// Draws the form's labels in the theme's secondary text color. Without a `theme`, it uses
    /// the one the layout was created with.
    public func drawLabels(theme: InterfaceTheme? = nil) {
        let theme = theme ?? self.theme
        for field in fields {
            theme.drawText(
                field.label,
                x: Int(clamping: field.labelPosition.x),
                y: Int(clamping: field.labelPosition.y),
                size: theme.textSizes.label,
                color: theme.secondaryText
            )
        }
    }
}
