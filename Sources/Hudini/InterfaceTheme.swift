import Foundation
import Raylib

/// The colors, font, text sizes, and corners used to draw Hudini components.
///
/// Pass the same theme to every component in a screen, and to functions that measure as well as
/// draw, such as `ButtonRow.buttonIndex`, so what they measure matches what is drawn.
public struct InterfaceTheme: Sendable {
    /// Highlights focused and selected interface elements.
    public private(set) var accent: Color
    /// Draws words on `accent`, such as a chosen button's. Unless the theme is given one, it's white
    /// or near-black, whichever reads better there.
    public var accentText: Color {
        givenAccentText ?? Self.readable(on: accent)
    }
    private var givenAccentText: Color?
    /// Fills text fields and other editable controls.
    public private(set) var inputBackground: Color
    /// Fills a UIScript `<Box>`, the page a window's content sits on. Unless the theme is given one,
    /// it's `inputBackground`.
    public var page: Color {
        givenPage ?? look?.page ?? inputBackground
    }
    private var givenPage: Color?
    /// Fills lists and buttons no style colors: `page` when the theme has one of its own, or `panel`.
    var raised: Color {
        givenPage ?? look?.page ?? panel
    }
    /// Fills window close controls.
    public private(set) var closeButton: Color
    /// Marks a hovered close control.
    public private(set) var closeMark: Color
    /// Fills window minimize controls.
    public private(set) var minimizeButton: Color
    /// Marks a hovered minimize control.
    public private(set) var minimizeMark: Color
    /// Dims the content behind a modal panel.
    public private(set) var overlay: Color
    /// Marks invalid values, validation messages, and text in the UIScript `warning` role.
    public private(set) var error: Color
    /// Draws good news, such as money coming in: text in the UIScript `good` role. Unless the theme
    /// is given one, it's a green that reads on a dark or a light panel, as `isDark` says.
    public var good: Color {
        givenGood ?? (isDark ? Color(r: 127, g: 211, b: 154, a: 255) : Color(r: 27, g: 107, b: 56, a: 255))
    }
    private var givenGood: Color?
    /// Fills windows and panels.
    public private(set) var panel: Color
    /// The color a window fades to at its bottom edge, or `nil` for a flat `panel`.
    public private(set) var panelBottom: Color?
    /// Outlines windows, controls, and buttons.
    public private(set) var border: Color
    /// Draws primary labels and content.
    public private(set) var text: Color
    /// Draws secondary or inactive content.
    public private(set) var secondaryText: Color
    /// Fills window title bars.
    public private(set) var titleBar: Color
    /// The color a title bar fades to at its bottom edge, for a glossy look, or `nil` for a flat
    /// `titleBar`.
    public private(set) var titleBarBottom: Color?
    /// Draws window titles. Unless the theme is given one, it's `text`.
    public var titleText: Color {
        givenTitleText ?? look?.titleText ?? text
    }
    private var givenTitleText: Color?
    /// Fills the title bar of a window behind the one in front. Unless the theme is given one, it's
    /// `panel`.
    public var backTitleBar: Color {
        givenBackTitleBar ?? panel
    }
    private var givenBackTitleBar: Color?
    /// Draws the title of a window behind the one in front. Unless the theme is given one, it's
    /// `secondaryText`.
    public var backTitleText: Color {
        givenBackTitleText ?? look?.backTitleText ?? secondaryText
    }
    private var givenBackTitleText: Color?
    /// The shadow under windows, deepest under the one in front. Its alpha is how dark it gets, and a
    /// see-through color, with an alpha of zero, draws none.
    public private(set) var windowShadow: Color
    /// Fills the chosen tab, toolbar item, and sidebar row. Unless the theme is given one, it's
    /// `accent`.
    public var chosenTab: Color {
        givenChosenTab ?? look?.chosenTab ?? accent
    }
    private var givenChosenTab: Color?
    /// Draws the words of the chosen tab, toolbar item, and sidebar row. Unless the theme is given
    /// one, it's `accentText`, or what reads on the `chosenTab` it was given.
    public var chosenTabText: Color {
        givenChosenTabText ?? givenChosenTab.map(Self.readable) ?? look.map { $0.chosenTabText ?? accent } ?? accentText
    }
    private var givenChosenTabText: Color?
    /// Fills a list's selected item. Unless the theme is given one, it's `panel` tinted with `accent`.
    public var selectedItem: Color {
        if let color = givenSelectedItem ?? look?.selectedItem {
            return color
        }
        var tint = ScrollBar.blend(panel, accent, 0.2)
        tint.a = 255
        return tint
    }
    private var givenSelectedItem: Color?
    /// Draws a list's selected item, or `nil` to leave it the list's own color. A solid
    /// `selectedItem` needs one, and a pale tint doesn't.
    public private(set) var selectedItemText: Color?
    /// Fills a menu's highlighted item and an open menu's title. Unless the theme is given one,
    /// it's `selectedItem`.
    public var menuHighlight: Color {
        givenMenuHighlight ?? selectedItem
    }
    /// Draws the text of a menu's highlighted item and an open menu's title. Unless the theme is
    /// given one, it's `accent`.
    public var menuHighlightedText: Color {
        givenMenuHighlightedText ?? accent
    }
    // The menu colors the theme was given, kept apart so a theme made from this one with another
    // `selectedItem` or `accent` still follows it.
    private var givenMenuHighlight: Color?
    private var givenMenuHighlightedText: Color?

    /// What Hudini's own looks draw in colors no other theme could guess. A theme that sets a surface or
    /// text color of its own drops these, so they never show up beside a game's colors.
    private struct Look: Sendable {
        let page: Color
        let titleText: Color
        let backTitleText: Color
        let chosenTab: Color
        /// The chosen tab's words, or `nil` for the accent.
        let chosenTabText: Color?
        /// The tint of a selected row, until the theme has another accent.
        var selectedItem: Color?

        static let dark = Look(
            page: Color(r: 44, g: 52, b: 63, a: 255),
            titleText: Color(r: 255, g: 255, b: 255, a: 255),
            backTitleText: Color(r: 134, g: 147, b: 165, a: 255),
            chosenTab: Color(r: 34, g: 40, b: 49, a: 255),
            chosenTabText: nil,
            selectedItem: Color(r: 74, g: 64, b: 40, a: 255)
        )
        static let light = Look(
            page: Color(r: 255, g: 255, b: 255, a: 255),
            titleText: Color(r: 255, g: 255, b: 255, a: 255),
            backTitleText: Color(r: 90, g: 102, b: 115, a: 255),
            chosenTab: Color(r: 230, g: 233, b: 237, a: 255),
            chosenTabText: Color(r: 32, g: 38, b: 46, a: 255),
            selectedItem: Color(r: 246, g: 227, b: 184, a: 255)
        )
    }
    private var look: Look?
    /// The shadow under an open menu, or `nil`, the default, for none. It's soft, like
    /// a window's, and also under an open popup.
    public private(set) var menuShadow: Color?
    /// The font every component draws with, or `nil` for the one Hudini carries, ``BuiltInFont``.
    ///
    /// Hudini loads, sharpens for the ``InterfaceScale``, and looks after its own. For raylib's pixel
    /// font, pass `GetFontDefault()`.
    ///
    /// The host owns the font: load it after `InitWindow`, keep it loaded while the theme is in
    /// use, and unload it before `CloseWindow`. Load it at the size it is mostly drawn at, since
    /// raylib scales its one atlas for other sizes. raylib's text filter is the host's to set too.
    ///
    /// Marked unsafe because `Font` holds pointers and isn't `Sendable`. The theme never changes
    /// them, and only its main-actor drawing and measuring methods read them, so a theme can be
    /// passed between threads while raylib still reads its fonts on the window's thread.
    public private(set) nonisolated(unsafe) var font: Font?
    /// A fixed-width font for text a UIScript `<Style>` marks `font="monospace"`, such as code or
    /// a terminal, or `nil` to draw that text in `font`.
    ///
    /// The host owns it the same way as `font`, and it draws with the same `fontSpacing`.
    public private(set) nonisolated(unsafe) var monospaceFont: Font?
    /// The font window titles draw in, such as a bolder one, or `nil` to draw them in `font`. A theme
    /// with neither draws them in the bold cut of ``BuiltInFont``.
    ///
    /// The host owns it the same way as `font`, and it draws with the same `fontSpacing`.
    public private(set) nonisolated(unsafe) var titleFont: Font?
    /// The pixels between characters when drawing with `font`. The built-in font and raylib's pixel
    /// font have their own spacing, so it has no effect on them.
    public private(set) var fontSpacing: Float
    /// The sizes components draw their text at.
    public private(set) var textSizes: TextSizes
    /// The radius of the corners of windows, panels, buttons, fields, and lists, in pixels, or
    /// zero for square ones. A shape too small for it uses the largest radius that fits.
    ///
    /// Clicks still land on the whole rectangle, including just outside a rounded corner. raylib
    /// leaves curves jagged unless the host sets `.msaa4xHint` before `InitWindow`.
    public private(set) var cornerRadius: Float
    /// Whether this is a dark look, with light text on a dark `panel`. A UIScript style's `dark`
    /// color twins apply on a dark theme. Unless the theme is told, it goes by how dark `panel` is.
    public private(set) var isDark: Bool

    /// The sizes components draw their text at, in pixels.
    ///
    /// Title bars, buttons, and panels keep their heights, so a size much larger than the default
    /// can outgrow them. ``TextField``, ``TextArea``, ``TextList``, and a UIScript `<Style>` can each
    /// set their own size, which wins over these.
    public struct TextSizes: Sendable, Equatable {
        /// Window titles.
        public let title: Int
        /// Form labels.
        public let label: Int
        /// Lists, panel messages, toolbar items, the notice button, and UIScript text and buttons.
        public let body: Int
        /// ``ButtonRow`` and ``ConfirmPanel`` buttons.
        public let button: Int
        /// ``TextField`` and ``TextArea``.
        public let input: Int
        /// UIScript tooltips, and text in the `caption` size role.
        public let tooltip: Int
        /// The message shown when a window title fails validation.
        public let problem: Int
        /// Text in the UIScript `largeTitle` size role.
        public let largeTitle: Int

        /// Creates a set of sizes, all positive. Unspecified sizes use Hudini's standard ones.
        ///
        /// Each parameter sets the property of the same name.
        public init(
            title: Int = 16,
            label: Int = 14,
            body: Int = 14,
            button: Int = 14,
            input: Int = 14,
            tooltip: Int = 12,
            problem: Int = 12,
            largeTitle: Int = 22
        ) {
            precondition(
                [title, label, body, button, input, tooltip, problem, largeTitle].allSatisfy { $0 > 0 },
                "text sizes must be positive"
            )
            self.title = title
            self.label = label
            self.body = body
            self.button = button
            self.input = input
            self.tooltip = tooltip
            self.problem = problem
            self.largeTitle = largeTitle
        }
    }

    /// Creates a theme. Anything left out uses Hudini's standard look, or follows the colors given, as
    /// each property says.
    ///
    /// Each parameter sets the property of the same name. Without `isDark`, the theme goes by how
    /// dark `panel` is.
    ///
    /// Giving any of `panel`, `panelBottom`, `inputBackground`, `text`, `secondaryText`, `titleBar`, or
    /// `titleBarBottom` makes the look your own: `page`, `titleText`, `backTitleText`, and `chosenTab`
    /// then follow your colors rather than the standard look's. Set the rest of those seven with it, so
    /// text reads on what it's drawn on.
    public init(
        accent: Color? = nil,
        accentText: Color? = nil,
        page: Color? = nil,
        inputBackground: Color? = nil,
        closeButton: Color = Color(r: 236, g: 95, b: 86, a: 255),
        closeMark: Color = Color(r: 90, g: 20, b: 16, a: 255),
        minimizeButton: Color = Color(r: 245, g: 170, b: 60, a: 255),
        minimizeMark: Color = Color(r: 100, g: 60, b: 10, a: 255),
        overlay: Color = Color(r: 0, g: 0, b: 0, a: 140),
        error: Color = Color(r: 255, g: 143, b: 133, a: 255),
        good: Color? = nil,
        panel: Color? = nil,
        panelBottom: Color? = nil,
        border: Color = Color(r: 70, g: 81, b: 96, a: 255),
        text: Color? = nil,
        secondaryText: Color? = nil,
        titleBar: Color? = nil,
        titleBarBottom: Color? = nil,
        titleText: Color? = nil,
        backTitleBar: Color? = nil,
        backTitleText: Color? = nil,
        windowShadow: Color = Color(r: 0, g: 0, b: 0, a: 110),
        chosenTab: Color? = nil,
        chosenTabText: Color? = nil,
        selectedItem: Color? = nil,
        selectedItemText: Color? = nil,
        menuHighlight: Color? = nil,
        menuHighlightedText: Color? = nil,
        menuShadow: Color? = nil,
        font: Font? = nil,
        monospaceFont: Font? = nil,
        titleFont: Font? = nil,
        fontSpacing: Float = 1,
        textSizes: TextSizes = TextSizes(),
        cornerRadius: Float = 8,
        isDark: Bool? = nil
    ) {
        precondition(cornerRadius.isFinite && cornerRadius >= 0, "cornerRadius must not be negative")
        self.accent = accent ?? Color(r: 240, g: 190, b: 90, a: 255)
        givenAccentText = accentText
        givenPage = page
        self.inputBackground = inputBackground ?? Color(r: 20, g: 24, b: 30, a: 255)
        self.closeButton = closeButton
        self.closeMark = closeMark
        self.minimizeButton = minimizeButton
        self.minimizeMark = minimizeMark
        self.overlay = overlay
        self.error = error
        givenGood = good
        let shownPanel = panel ?? Color(r: 34, g: 40, b: 49, a: 255)
        self.panel = shownPanel
        self.panelBottom = panelBottom
        self.border = border
        self.text = text ?? Color(r: 232, g: 236, b: 242, a: 255)
        self.secondaryText = secondaryText ?? Color(r: 169, g: 180, b: 194, a: 255)
        self.titleBar = titleBar ?? Color(r: 57, g: 67, b: 79, a: 255)
        self.titleBarBottom = titleBarBottom
        givenTitleText = titleText
        givenBackTitleBar = backTitleBar
        givenBackTitleText = backTitleText
        self.windowShadow = windowShadow
        givenChosenTab = chosenTab
        givenChosenTabText = chosenTabText
        givenSelectedItem = selectedItem
        self.selectedItemText = selectedItemText
        givenMenuHighlight = menuHighlight
        givenMenuHighlightedText = menuHighlightedText
        self.menuShadow = menuShadow
        self.font = font
        self.monospaceFont = monospaceFont
        self.titleFont = titleFont
        self.fontSpacing = fontSpacing
        self.textSizes = textSizes
        self.cornerRadius = cornerRadius
        self.isDark = isDark ?? Self.isDark(shownPanel)
        let ownColors = [panel, panelBottom, inputBackground, text, secondaryText, titleBar, titleBarBottom]
        look = ownColors.contains { $0 != nil } ? nil : .dark
        if accent != nil {
            look?.selectedItem = nil
        }
    }

    // Whether a background reads as dark: its brightness, weighted the way the eye sees each
    // channel, is below the middle.
    static func isDark(_ background: Color) -> Bool {
        let brightness = (0.299 * Float(background.r)) + (0.587 * Float(background.g)) + (0.114 * Float(background.b))
        return brightness < 128
    }

    /// How far apart two colors are in brightness, as WCAG measures it: 1 for the same, 21 for black on
    /// white. Text needs about 4.5.
    static func contrast(_ first: Color, _ second: Color) -> Double {
        func luminance(_ color: Color) -> Double {
            func linear(_ channel: UInt8) -> Double {
                let value = Double(channel) / 255
                return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
            }
            return (0.2126 * linear(color.r)) + (0.7152 * linear(color.g)) + (0.0722 * linear(color.b))
        }
        let (one, other) = (luminance(first), luminance(second))
        return (max(one, other) + 0.05) / (min(one, other) + 0.05)
    }

    /// White or near-black, whichever reads better on `background`.
    static func readable(on background: Color) -> Color {
        let white = Color(r: 255, g: 255, b: 255, a: 255)
        let dark = Color(r: 20, g: 20, b: 20, a: 255)
        return contrast(white, background) >= contrast(dark, background) ? white : dark
    }

    /// The look a game gets before it chooses one: slate, with an amber accent, rounded corners, and a
    /// shadow under its windows. ``standardLight`` is its light twin.
    public static let standard = InterfaceTheme()

    /// The light twin of ``standard``: a white page in a pale frame, under a dark title bar, with the
    /// amber darkened until it reads on white.
    public static let standardLight: InterfaceTheme = {
        var theme = InterfaceTheme(
            accent: Color(r: 138, g: 90, b: 0, a: 255),
            inputBackground: Color(r: 255, g: 255, b: 255, a: 255),
            overlay: Color(r: 0, g: 0, b: 0, a: 90),
            error: Color(r: 163, g: 35, b: 28, a: 255),
            panel: Color(r: 230, g: 233, b: 237, a: 255),
            border: Color(r: 180, g: 188, b: 198, a: 255),
            text: Color(r: 32, g: 38, b: 46, a: 255),
            secondaryText: Color(r: 78, g: 89, b: 102, a: 255),
            titleBar: Color(r: 44, g: 52, b: 63, a: 255)
        )
        theme.look = .light
        return theme
    }()

    /// The look Depot, the UIScript designer, gives new documents: a darker slate with the standard
    /// look's amber, made softer after GNOME's Adwaita, by way of VentureOS's HIG.
    ///
    /// Panels and title bars are opaque, so overlapping windows don't show through. Borders and
    /// quieter text are the text color at 20% and 58% over the panel rather than colors of their
    /// own (58% rather than Adwaita's 55%, so quieter text reads on the title bar too), fields sit a little darker than the panel instead of black, corners are rounded, and the
    /// title bar is flat. `depotLight` is its light twin.
    public static let depot = InterfaceTheme(
        inputBackground: Color(r: 18, g: 21, b: 27, a: 255),
        minimizeButton: Color(r: 245, g: 178, b: 50, a: 255),
        panel: Color(r: 26, g: 30, b: 38, a: 255),
        border: Color(r: 66, g: 70, b: 78, a: 255),
        secondaryText: Color(r: 143, g: 147, b: 154, a: 255),
        titleBar: Color(r: 38, g: 43, b: 52, a: 255),
        cornerRadius: 6
    )

    /// The light twin of `depot`: Adwaita's neutral surfaces, with the amber accent darkened until
    /// it stands out from white.
    ///
    /// Quieter text is the text color at 68% rather than `depot`'s 58%, so small text on a light
    /// panel stays readable.
    public static let depotLight = InterfaceTheme(
        accent: Color(r: 176, g: 122, b: 14, a: 255),
        inputBackground: Color(r: 255, g: 255, b: 255, a: 255),
        minimizeButton: Color(r: 245, g: 178, b: 50, a: 255),
        overlay: Color(r: 0, g: 0, b: 0, a: 90),
        error: Color(r: 192, g: 28, b: 40, a: 255),
        panel: Color(r: 250, g: 250, b: 251, a: 255),
        border: Color(r: 210, g: 210, b: 212, a: 255),
        text: Color(r: 51, g: 51, b: 56, a: 255),
        secondaryText: Color(r: 115, g: 115, b: 118, a: 255),
        titleBar: Color(r: 255, g: 255, b: 255, a: 255),
        selectedItem: Color(r: 218, g: 218, b: 220, a: 255),
        cornerRadius: 6
    )

    /// This theme drawing its text in `monospaceFont`, or the theme itself when it has none. A
    /// monospace font with no texture counts as none, as for `font`, so the text stays in `font`.
    var monospaced: InterfaceTheme {
        guard let monospaceFont, monospaceFont.texture.id != 0 else {
            return self
        }
        return drawing(in: monospaceFont)
    }

    /// This theme drawing its text in `titleFont`. Without one, or with one that has no texture, it's the
    /// theme itself, or the built-in font's bold cut when it has no `font` either.
    var titled: InterfaceTheme {
        guard let titleFont, titleFont.texture.id != 0 else {
            var theme = self
            theme.builtInCut = .title
            return theme
        }
        return drawing(in: titleFont)
    }

    /// This theme drawing its text in `font`, such as for a style that names an appearance font. Its
    /// other fonts stay.
    func drawing(in font: Font) -> InterfaceTheme {
        var theme = self
        theme.font = font
        return theme
    }

    /// Returns this theme with the fonts an appearance's `<Fonts>` names in place of its own.
    ///
    /// As with the theme's own fonts, the host owns the ones `loadFont` supplies: it caches them, so a
    /// font a ``UIView`` also loads isn't loaded twice, and unloads them before `CloseWindow`. A font
    /// `<Fonts>` leaves out, or that `loadFont` can't supply, keeps the theme's, so the host's
    /// `loadFont` is the place to report a font that didn't load.
    ///
    /// Pass the result to every component the game draws, including ``WindowFrame``, ``ButtonRow``,
    /// and ``NoticePanel``, and call this again on a new theme, such as when switching to dark mode.
    /// See `docs/design/2026-11-25-fonts.md`.
    ///
    /// - Parameters:
    ///   - appearance: The appearance whose `<Fonts>` names the fonts.
    ///   - loadFont: Loads a font file at a size, after `InitWindow`, or returns `nil` when it can't.
    /// - Returns: A copy of this theme with the appearance's fonts.
    public func withFonts(from appearance: Appearance, loadFont: (UIScript.FontResource) -> Font?) -> InterfaceTheme {
        guard let fonts = appearance.themeFonts else {
            return self
        }
        func load(_ name: String?) -> Font? {
            guard let name, let resource = appearance.fonts[name], let font = loadFont(resource),
                  font.texture.id != 0 else {
                return nil
            }
            return font
        }
        var theme = self
        theme.font = load(fonts.default) ?? font
        theme.monospaceFont = load(fonts.monospace) ?? monospaceFont
        theme.titleFont = load(fonts.title) ?? titleFont
        return theme
    }

    /// Returns this theme with an appearance's `<Theme>`s and `<Fonts>` applied, for one look.
    ///
    /// The `<Theme>` with no `mode` applies first, then the one for `mode`, if any, so a light and
    /// a dark theme can share what doesn't change. Whatever neither sets keeps this theme's value,
    /// and the fonts apply as ``withFonts(from:loadFont:)`` applies them.
    ///
    /// With a `mode`, the result is dark exactly when the mode is. Without one, it's dark when its
    /// `panel` is, if the appearance set a `panel`, and as dark as this theme otherwise.
    ///
    /// ```swift
    /// let appearance = try Appearance(contentsOf: appearanceURL)
    /// let theme = InterfaceTheme.standard.withAppearance(appearance, mode: isDarkMode ? .dark : .light) { font in
    ///     loadFont(font)
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - appearance: The appearance whose themes and fonts to apply.
    ///   - mode: The look to apply, or `nil` to apply only the theme for any look.
    ///   - loadFont: Supplies each font the appearance's `<Fonts>` names, after `InitWindow`. The
    ///     host owns the fonts.
    /// - Returns: The theme with the appearance's settings in place.
    public func withAppearance(
        _ appearance: Appearance,
        mode: Appearance.Theme.Mode?,
        loadFont: (UIScript.FontResource) -> Font?
    ) -> InterfaceTheme {
        var theme = self
        for settings in appearance.themes where settings.mode == nil || settings.mode == mode {
            theme = theme.applying(settings)
        }
        return theme.withFonts(from: appearance, loadFont: loadFont)
    }

    // This theme with what one `<Theme>` sets.
    private func applying(_ settings: Appearance.Theme) -> InterfaceTheme {
        var theme = self
        for (name, color) in settings.colors {
            theme.set(name, to: color)
            if Self.surfaceColors.contains(name) {
                theme.look = nil
            }
        }
        let sizes = settings.textSizes
        theme.textSizes = TextSizes(
            title: sizes[.title] ?? textSizes.title,
            label: sizes[.label] ?? textSizes.label,
            body: sizes[.body] ?? textSizes.body,
            button: sizes[.button] ?? textSizes.button,
            input: sizes[.input] ?? textSizes.input,
            tooltip: sizes[.tooltip] ?? textSizes.tooltip,
            problem: sizes[.problem] ?? textSizes.problem,
            largeTitle: sizes[.largeTitle] ?? textSizes.largeTitle
        )
        theme.fontSpacing = settings.fontSpacing ?? fontSpacing
        theme.cornerRadius = settings.cornerRadius ?? cornerRadius
        theme.isDark = switch settings.mode {
        case .dark?: true
        case .light?: false
        case nil: settings.colors[.panel].map(Self.isDark) ?? isDark
        }
        return theme
    }

    // The colors that make a look a game's own, the same ones `init` goes by.
    private static let surfaceColors: Set<Appearance.Theme.ColorName> = [
        .panel, .panelBottom, .inputBackground, .text, .secondaryText, .titleBar, .titleBarBottom,
    ]

    private mutating func set(_ name: Appearance.Theme.ColorName, to color: Color) {
        switch name {
        case .accent:
            accent = color
            look?.selectedItem = nil
        case .accentText: givenAccentText = color
        case .page: givenPage = color
        case .inputBackground: inputBackground = color
        case .closeButton: closeButton = color
        case .closeMark: closeMark = color
        case .minimizeButton: minimizeButton = color
        case .minimizeMark: minimizeMark = color
        case .overlay: overlay = color
        case .error: error = color
        case .good: givenGood = color
        case .panel: panel = color
        case .panelBottom: panelBottom = color
        case .border: border = color
        case .text: text = color
        case .secondaryText: secondaryText = color
        case .titleBar: titleBar = color
        case .titleBarBottom: titleBarBottom = color
        case .titleText: givenTitleText = color
        case .backTitleBar: givenBackTitleBar = color
        case .backTitleText: givenBackTitleText = color
        case .windowShadow: windowShadow = color
        case .chosenTab: givenChosenTab = color
        case .chosenTabText: givenChosenTabText = color
        case .selectedItem: givenSelectedItem = color
        case .selectedItemText: selectedItemText = color
        case .menuHighlight: givenMenuHighlight = color
        case .menuHighlightedText: givenMenuHighlightedText = color
        case .menuShadow: menuShadow = color
        }
    }

    /// Draws text in the theme's font, the way every Hudini control does, so a game's own drawing
    /// matches its controls.
    ///
    /// Call it while drawing, between `BeginDrawing` and `EndDrawing`.
    ///
    /// - Parameters:
    ///   - text: The text to draw.
    ///   - x: The left edge, in pixels.
    ///   - y: The top edge, in pixels.
    ///   - size: The text size, in pixels.
    ///   - color: The text's color.
    @MainActor
    public func drawText(_ text: String, x: Int, y: Int, size: Int, color: Color) {
        // On whole pixels, so its letters stay as sharp as the font.
        let corner = InterfaceScale.current.onPixels(Rectangle(x: Float(x), y: Float(y), width: 0, height: 0))
        let place = Vector2(x: corner.x, y: corner.y)
        switch typeface {
        case let .own(font):
            DrawTextEx(font, text, place, Float(size), fontSpacing, color)
        case let .builtIn(font):
            DrawTextEx(font, text, place, Float(size), 0, color)
        case .pixel:
            // As raylib's DrawText does, but with a place that may be between units.
            let size = max(size, 10)
            DrawTextEx(GetFontDefault(), text, place, Float(size), Float(size / 10), color)
        }
    }

    /// Returns how wide ``drawText(_:x:y:size:color:)`` draws `text`, in pixels.
    ///
    /// Measuring needs raylib's window, and returns zero before `InitWindow`.
    ///
    /// - Parameters:
    ///   - text: The text to measure.
    ///   - size: The text size, in pixels.
    @MainActor
    public func textWidth(of text: String, size: Int) -> Int {
        switch typeface {
        case let .own(font):
            Int(clamping: MeasureTextEx(font, text, Float(size), fontSpacing).x.rounded(.up))
        case let .builtIn(font):
            Int(clamping: MeasureTextEx(font, text, Float(size), 0).x.rounded(.up))
        case .pixel:
            MeasureText(text, size)
        }
    }

    /// Wraps `text` into lines that fit `maximumWidth` pixels when drawn with
    /// ``drawText(_:x:y:size:color:)``, breaking between words where it can. See ``TextWrapper``.
    ///
    /// - Parameters:
    ///   - text: The text to wrap.
    ///   - size: The text size, in pixels.
    ///   - maximumWidth: The widest a line may be, in pixels.
    /// - Returns: The lines, top to bottom.
    @MainActor
    public func wrappedLines(for text: String, size: Int, maximumWidth: Int) -> [String] {
        TextWrapper.lines(for: text, maximumWidth: maximumWidth) { textWidth(of: $0, size: size) }
    }

    /// Returns `text`, cut and ended with `...` when it's wider than `room` pixels, as a control
    /// with `overflow="shorten"` shows it. It's the dots alone when nothing else fits.
    ///
    /// It measures the text, so keep the result rather than working it out every frame.
    ///
    /// - Parameters:
    ///   - text: One line of text.
    ///   - size: The text size, in pixels.
    ///   - room: The widest the result may be, in pixels.
    @MainActor
    public func fitted(_ text: String, size: Int, in room: Float) -> String {
        TextWrapper.shortened(text, maximumWidth: Int(clamping: room)) { textWidth(of: $0, size: size) }
    }

    /// Draws what steps back on the front window's title bar: the tabs not chosen, and a title field's
    /// placeholder. It follows `titleText` when the theme sets one, since the title bar may be dark
    /// over a light page.
    var quietTitleText: Color {
        (givenTitleText ?? look?.titleText).map { ScrollBar.blend($0, titleBar, 0.25) } ?? secondaryText
    }

    /// Draws a tick as two lines, since a game's font may hold only ASCII.
    ///
    /// - Parameters:
    ///   - left: The middle of the left edge of the square it fits in.
    ///   - size: The square's side, in pixels.
    ///   - color: The tick's color.
    @MainActor
    func drawCheck(at left: Vector2, size: Float, color: Color) {
        let unit = size / 8
        let bottom = Vector2(x: left.x + unit * 3, y: left.y + unit * 2.5)
        DrawLineEx(Vector2(x: left.x + unit, y: left.y), bottom, 2, color)
        DrawLineEx(bottom, Vector2(x: left.x + unit * 7, y: left.y - unit * 3), 2, color)
    }

    /// Fills a shape with the theme's corners, or a plain rectangle when `cornerRadius` is zero.
    ///
    /// - Parameters:
    ///   - bounds: The shape to fill.
    ///   - color: The fill color.
    @MainActor
    public func fillRectangle(_ bounds: Rectangle, _ color: Color) {
        let radius = cornerRadius(for: bounds)
        guard radius > 0 else {
            Shape.fill(bounds, color)
            return
        }
        let bounds = InterfaceScale.current.onPixels(bounds)
        DrawRectangleRounded(bounds, radius * 2 / min(bounds.width, bounds.height), Shape.cornerSegments, color)
    }

    /// This theme with corners no rounder than `radius`, for shapes that would turn into circles.
    func corners(atMost radius: Float) -> InterfaceTheme {
        var theme = self
        theme.cornerRadius = min(cornerRadius, radius)
        return theme
    }

    /// Outlines a shape with the theme's corners, drawing inside `bounds` as a square outline does.
    ///
    /// - Parameters:
    ///   - bounds: The shape to outline.
    ///   - color: The outline's color.
    ///   - thickness: The outline's width, in pixels.
    @MainActor
    public func outlineRectangle(_ bounds: Rectangle, _ color: Color, thickness: Float = 1) {
        Shape.outline(bounds, color, thickness: thickness, radius: cornerRadius(for: bounds))
    }

    /// A button's fill while the pointer is on it: a step toward its words.
    static func pointedAt(_ fill: Color, text: Color) -> Color {
        ScrollBar.blend(fill, text, 0.12)
    }

    /// Draws a button of one of Hudini's own panels. The one that `leads`, which Enter presses, fills with
    /// the accent.
    @MainActor
    func drawPanelButton(_ label: String, in bounds: Rectangle, size: Int, leads: Bool) {
        let fill = leads ? accent : raised
        let color = leads ? accentText : text
        let isPointedAt = CheckCollisionPointRec(InterfaceScale.current.pointer, bounds)
        fillRectangle(bounds, isPointedAt ? Self.pointedAt(fill, text: color) : fill)
        outlineRectangle(bounds, leads ? accent : border)
        drawText(
            label,
            x: Int(clamping: bounds.x + ((bounds.width - Float(textWidth(of: label, size: size))) / 2)),
            y: Int(clamping: bounds.y + ((bounds.height - Float(size)) / 2)),
            size: size,
            color: color
        )
    }

    /// Fills a title bar, rounding only its top corners, from `titleBar` to `titleBarBottom`, the way
    /// ``WindowFrame`` does. A window behind the one in front has a flat `backTitleBar` instead.
    ///
    /// - Parameters:
    ///   - bar: The title bar.
    ///   - isInFront: Whether it's the window in front's.
    @MainActor
    public func fillTitleBar(_ bar: Rectangle, isInFront: Bool = true) {
        let radius = cornerRadius(for: bar)
        guard radius > 0 || (isInFront && titleBarBottom != nil) else {
            Shape.fill(bar, isInFront ? titleBar : backTitleBar)
            return
        }
        // raylib has no rounded gradient, so each row of pixels is its own rectangle, inset to follow the
        // corner.
        let scale = InterfaceScale.current
        let bar = scale.pixels(under: bar)
        let rowCount = Int(clamping: bar.height)
        for row in 0..<max(rowCount, 0) {
            let inset = Self.cornerInset(ofRow: row, radius: radius * scale.factor)
            DrawRectangleRec(
                scale.units(over: Rectangle(x: bar.x + inset, y: bar.y + Float(row), width: bar.width - (inset * 2), height: 1)),
                isInFront ? titleBarColor(ofRow: row, rowCount: rowCount) : backTitleBar
            )
        }
    }

    /// Fills a window with `panel`, fading to `panelBottom` when the theme has one, with the theme's
    /// corners.
    @MainActor
    func fillPanel(_ bounds: Rectangle) {
        guard let panelBottom else {
            fillRectangle(bounds, panel)
            return
        }
        let scale = InterfaceScale.current
        let radius = cornerRadius(for: bounds) * scale.factor
        let box = scale.pixels(under: bounds)
        let rowCount = Int(clamping: box.height)
        guard rowCount > 0, box.width > 0 else {
            return
        }
        let cornerRows = min(Int(radius.rounded(.up)), rowCount / 2)
        func color(_ row: Int) -> Color {
            ScrollBar.blend(panel, panelBottom, Float(row) / Float(max(1, rowCount - 1)))
        }
        // raylib has no rounded gradient, so the corners' rows are each drawn by themselves.
        for row in Array(0..<cornerRows) + Array((rowCount - cornerRows)..<rowCount) {
            let inset = Self.cornerInset(ofRow: min(row, rowCount - 1 - row), radius: radius)
            DrawRectangleRec(
                scale.units(over: Rectangle(x: box.x + inset, y: box.y + Float(row), width: box.width - (inset * 2), height: 1)),
                color(row)
            )
        }
        let middle = Rectangle(x: box.x, y: box.y + Float(cornerRows), width: box.width, height: Float(rowCount - (cornerRows * 2)))
        let (top, bottom) = (color(cornerRows), color(max(cornerRows, rowCount - 1 - cornerRows)))
        DrawRectangleGradientEx(scale.units(over: middle), top, bottom, bottom, top)
    }

    /// Draws `windowShadow` under a window: a deep one for the window in front, and a smaller, fainter one for
    /// a window behind it.
    @MainActor
    func drawWindowShadow(under bounds: Rectangle, isInFront: Bool) {
        (isInFront ? SoftShadow.frontWindow : .backWindow).draw(under: bounds, windowShadow, cornerRadius: cornerRadius(for: bounds))
    }

    /// Draws `menuShadow`, if the theme has one, under an open menu or popup.
    @MainActor
    func drawMenuShadow(under bounds: Rectangle) {
        if let menuShadow {
            SoftShadow.menu.draw(under: bounds, menuShadow, cornerRadius: cornerRadius(for: bounds))
        }
    }

    /// Shades a sidebar down a window's left edge with the title bar's color, rounding its bottom-left
    /// corner by `radius` to follow the window's.
    @MainActor
    func fillSidebar(_ strip: Rectangle, radius: Float) {
        let scale = InterfaceScale.current
        let strip = scale.pixels(under: strip)
        let radius = radius * scale.factor
        let rowCount = Int(clamping: strip.height)
        let cornerRows = min(Int(radius.rounded(.up)), rowCount)
        DrawRectangleRec(
            scale.units(over: Rectangle(x: strip.x, y: strip.y, width: strip.width, height: Float(rowCount - cornerRows))),
            titleBar
        )
        for row in 0..<cornerRows {
            // Counted up from the bottom, which is where the corner is.
            let inset = Self.cornerInset(ofRow: row, radius: radius)
            DrawRectangleRec(
                scale.units(over: Rectangle(x: strip.x + inset, y: strip.y + Float(rowCount - 1 - row), width: strip.width - inset, height: 1)),
                titleBar
            )
        }
    }

    /// Returns the radius ``fillRectangle(_:_:)`` draws `bounds` with: `cornerRadius`, or the largest
    /// that fits a smaller shape.
    public func cornerRadius(for bounds: Rectangle) -> Float {
        max(0, min(cornerRadius, min(bounds.width, bounds.height) / 2))
    }

    /// How far a row of pixels starts inside the edge of a shape whose corner has this radius.
    static func cornerInset(ofRow row: Int, radius: Float) -> Float {
        guard Float(row) < radius else {
            return 0
        }
        let distance = radius - (Float(row) + 0.5)
        return radius - ((radius * radius) - (distance * distance)).squareRoot()
    }

    /// Fills the bar across a shell's top as a title bar's, with square corners to meet the screen's.
    @MainActor
    func fillShellBar(_ bar: Rectangle) {
        Self.fillSquare(bar, from: titleBar, to: titleBarBottom)
    }

    /// Fills a drawer in the panel's colors, with square corners to meet the screen's.
    @MainActor
    func fillDrawer(_ bounds: Rectangle) {
        Self.fillSquare(bounds, from: panel, to: panelBottom)
    }

    @MainActor
    private static func fillSquare(_ bounds: Rectangle, from top: Color, to bottom: Color?) {
        guard let bottom else {
            Shape.fill(bounds, top)
            return
        }
        DrawRectangleGradientV(
            Int(clamping: bounds.x), Int(clamping: bounds.y),
            Int(clamping: bounds.width.rounded(.up)), Int(clamping: bounds.height), top, bottom
        )
    }

    /// The color of one row of a title bar, reaching `titleBarBottom` on the last row.
    func titleBarColor(ofRow row: Int, rowCount: Int) -> Color {
        guard let titleBarBottom, rowCount > 1 else {
            return titleBar
        }
        let progress = Float(row) / Float(rowCount - 1)
        func mixed(_ top: UInt8, _ bottom: UInt8) -> UInt8 {
            UInt8((Float(top) + ((Float(bottom) - Float(top)) * progress)).rounded())
        }
        return Color(
            r: mixed(titleBar.r, titleBarBottom.r),
            g: mixed(titleBar.g, titleBarBottom.g),
            b: mixed(titleBar.b, titleBarBottom.b),
            a: mixed(titleBar.a, titleBarBottom.a)
        )
    }

    // Which cut of the built-in font text draws in when the theme has no font.
    private var builtInCut = BuiltInFont.text

    private enum Typeface {
        case own(Font)
        case builtIn(Font)
        case pixel
    }

    // raylib draws a font with no texture in its default font but measures it as empty, so such a
    // font counts as none, which keeps drawing and measuring in step.
    @MainActor
    private var typeface: Typeface {
        if let font, font.texture.id != 0 {
            return font.texture.id == GetFontDefault().texture.id ? .pixel : .own(font)
        }
        return BuiltInFont.shared(builtInCut).map(Typeface.builtIn) ?? .pixel
    }
}
