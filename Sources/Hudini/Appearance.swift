import Foundation
import Raylib

/// The images, styles, fonts, and scroll bar art a game's windows share, read from one appearance
/// document that the game loads.
///
/// An appearance is a Hudini feature, not part of the UIScript spec. It holds UIScript's own
/// `<Image>` and `<Style>` elements, a `<ScrollBar>` naming the images a list's or text area's
/// scroll bar draws with, `<Font>` files, which `<Fonts>` makes the theme's fonts and a `<Style>`
/// can name in its `font`, and `<Theme>`s, which set the theme's colors, text sizes, and corners
/// for any look, or only a light or a dark one:
///
/// ```xml
/// <Appearance version="1">
///   <Theme accent="#3584E4" cornerRadius="10" bodySize="14"/>
///   <Theme mode="light" panel="#FAFAFB" text="#333338"/>
///   <Theme mode="dark" panel="#222226" text="#FFFFFF"/>
///   <Image name="scrollThumb" path="scroll/thumb.png"/>
///   <Image name="scrollUp" path="scroll/up.png" stateCount="4"/>
///   <ScrollBar thumb="scrollThumb" thumbCap="6" up="scrollUp"/>
///   <Font name="text" path="fonts/ComicNeue-Regular.ttf" size="32"/>
///   <Font name="tiles" path="fonts/B612Mono-Bold.ttf" size="48"/>
///   <Fonts default="text"/>
///   <Style name="chatText" textColor="#FFF99D" fontSize="body"/>
///   <Style name="tile" font="tiles" fontSize="title"/>
/// </Appearance>
/// ```
///
/// The document rules are UIScript's: elements sit directly under the root and hold no text, an
/// unknown element refuses the document, and an unknown attribute is skipped and listed in
/// `ignoredAttributes`. See `docs/design/2026-11-25-appearance.md` and
/// `docs/design/2026-11-25-fonts.md`.
///
/// A host applies the fonts and themes to its own theme with
/// ``InterfaceTheme/withAppearance(_:mode:loadFont:)``.
public struct Appearance: Sendable {
    /// The newest appearance version this reader understands. A newer one is refused.
    public static let supportedVersion = 1

    /// The scroll bar's width when the appearance doesn't give one, matching the classic bar.
    public static let defaultScrollBarWidth: Float = 15

    /// The version the document declares, which defaults to 1.
    public let version: Int

    /// Images keyed by name, which windows share.
    public let images: [String: UIScript.ImageResource]

    /// Styles keyed by name, which windows share.
    public let styles: [String: UIScript.Style]

    /// The art lists' and text areas' scroll bars draw with, or `nil` for the slim bar. One with no
    /// images is the classic bar, drawn from the theme.
    public let scrollBar: ScrollBar?

    /// Font files keyed by name, which `themeFonts` and styles name.
    public let fonts: [String: UIScript.FontResource]

    /// The fonts that replace the theme's, or `nil` to keep the theme's.
    public let themeFonts: ThemeFonts?

    /// The document's `<Theme>`s: at most one for any look, one for light, and one for dark.
    public let themes: [Theme]

    /// Names a style's `font` takes for the theme's fonts, which a `<Font>` can't use.
    static let reservedFontNames: Set<String> = ["interface", "monospace", "title"]

    /// Attributes this reader did not recognize and ignored.
    public let ignoredAttributes: [UIScript.IgnoredAttribute]

    /// The images a scroll bar draws with. A part without an image draws from the theme.
    ///
    /// The track and thumb come either from `thumb` and `track`, each stretched, or from one packed
    /// `slider` image, as The Sims Online draws them. See
    /// `docs/design/2026-11-26-packed-scroll-bar.md`.
    public struct ScrollBar: Sendable, Equatable {
        /// The bar's width in pixels, above 0. The arrows are as tall as the bar is wide. With
        /// `slider`, it's left at the default and unused: the bar is as wide as its art.
        public let width: Float

        /// The up arrow's image. With four states, it shows normal, pressed, hovered, and disabled.
        public let up: String?

        /// The down arrow's image, sliced as `up` is.
        public let down: String?

        /// The thumb's image, stretched to the thumb's length.
        public let thumb: String?

        /// Pixels at the thumb image's top and bottom that keep their size while its middle
        /// stretches. Zero stretches the whole image.
        public let thumbCap: Float

        /// An image stretched behind the thumb, between the arrows.
        public let track: String?

        /// One image holding the track and the thumb: the track in its top three-quarters, whose
        /// thirds keep their ends' shape while the middle stretches, and the thumb in its bottom
        /// quarter, drawn at its own size. With it, every part of the bar is drawn at its own
        /// size. It can't be combined with `thumb`, `track`, `thumbCap`, or `width`.
        public let slider: String?

        init(
            width: Float = Appearance.defaultScrollBarWidth,
            up: String? = nil,
            down: String? = nil,
            thumb: String? = nil,
            thumbCap: Float = 0,
            track: String? = nil,
            slider: String? = nil
        ) {
            self.width = width
            self.up = up
            self.down = down
            self.thumb = thumb
            self.thumbCap = thumbCap
            self.track = track
            self.slider = slider
        }

        /// The names of every image the bar draws with.
        public var imageNames: [String] {
            [up, down, thumb, track, slider].compactMap { $0 }
        }
    }

    /// The fonts an appearance's `<Fonts>` puts in place of the theme's, by `<Font>` name. A
    /// font left out keeps the theme's.
    public struct ThemeFonts: Sendable, Equatable {
        /// The font text uses without a `font` in its style, or with `font="interface"`. It
        /// replaces ``InterfaceTheme/font``.
        public let `default`: String?

        /// The font a style with `font="monospace"` uses. It replaces
        /// ``InterfaceTheme/monospaceFont``.
        public let monospace: String?

        /// The font window titles draw in. It replaces ``InterfaceTheme/titleFont``.
        public let title: String?

        init(default: String? = nil, monospace: String? = nil, title: String? = nil) {
            self.default = `default`
            self.monospace = monospace
            self.title = title
        }
    }

    /// Settings an appearance's `<Theme>` gives an ``InterfaceTheme``. Anything a theme leaves out
    /// keeps the host's value.
    ///
    /// Colors are hex only, `#RRGGBB` or `#RRGGBBAA`: unlike a style's, they can't name a role,
    /// since the roles are what a theme sets.
    public struct Theme: Sendable, Equatable {
        /// The look a theme is for.
        public enum Mode: String, Sendable, CaseIterable {
            /// Dark text on light surfaces.
            case light
            /// Light text on dark surfaces.
            case dark
        }

        /// An ``InterfaceTheme`` color a theme can set. Its raw value is the attribute's name, the
        /// same as the property's.
        public enum ColorName: String, Sendable, CaseIterable {
            /// Sets ``InterfaceTheme/accent``.
            case accent
            /// Sets ``InterfaceTheme/accentText``.
            case accentText
            /// Sets ``InterfaceTheme/page``.
            case page
            /// Sets ``InterfaceTheme/inputBackground``.
            case inputBackground
            /// Sets ``InterfaceTheme/closeButton``.
            case closeButton
            /// Sets ``InterfaceTheme/closeMark``.
            case closeMark
            /// Sets ``InterfaceTheme/minimizeButton``.
            case minimizeButton
            /// Sets ``InterfaceTheme/minimizeMark``.
            case minimizeMark
            /// Sets ``InterfaceTheme/overlay``.
            case overlay
            /// Sets ``InterfaceTheme/error``.
            case error
            /// Sets ``InterfaceTheme/good``.
            case good
            /// Sets ``InterfaceTheme/panel``.
            case panel
            /// Sets ``InterfaceTheme/panelBottom``.
            case panelBottom
            /// Sets ``InterfaceTheme/border``.
            case border
            /// Sets ``InterfaceTheme/text``.
            case text
            /// Sets ``InterfaceTheme/secondaryText``.
            case secondaryText
            /// Sets ``InterfaceTheme/titleBar``.
            case titleBar
            /// Sets ``InterfaceTheme/titleBarBottom``.
            case titleBarBottom
            /// Sets ``InterfaceTheme/titleText``.
            case titleText
            /// Sets ``InterfaceTheme/backTitleBar``.
            case backTitleBar
            /// Sets ``InterfaceTheme/backTitleText``.
            case backTitleText
            /// Sets ``InterfaceTheme/windowShadow``.
            case windowShadow
            /// Sets ``InterfaceTheme/chosenTab``.
            case chosenTab
            /// Sets ``InterfaceTheme/chosenTabText``.
            case chosenTabText
            /// Sets ``InterfaceTheme/selectedItem``.
            case selectedItem
            /// Sets ``InterfaceTheme/selectedItemText``.
            case selectedItemText
            /// Sets ``InterfaceTheme/menuHighlight``.
            case menuHighlight
            /// Sets ``InterfaceTheme/menuHighlightedText``.
            case menuHighlightedText
            /// Sets ``InterfaceTheme/menuShadow``.
            case menuShadow
        }

        /// One of ``InterfaceTheme/TextSizes``, which a theme sets with its name and `Size`, such
        /// as `bodySize`.
        public enum SizeName: String, Sendable, CaseIterable {
            /// Sets ``InterfaceTheme/TextSizes/title``, with `titleSize`.
            case title
            /// Sets ``InterfaceTheme/TextSizes/label``, with `labelSize`.
            case label
            /// Sets ``InterfaceTheme/TextSizes/body``, with `bodySize`.
            case body
            /// Sets ``InterfaceTheme/TextSizes/button``, with `buttonSize`.
            case button
            /// Sets ``InterfaceTheme/TextSizes/input``, with `inputSize`.
            case input
            /// Sets ``InterfaceTheme/TextSizes/tooltip``, with `tooltipSize`.
            case tooltip
            /// Sets ``InterfaceTheme/TextSizes/problem``, with `problemSize`.
            case problem
            /// Sets ``InterfaceTheme/TextSizes/largeTitle``, with `largeTitleSize`.
            case largeTitle

            /// The attribute that sets it, such as `bodySize`.
            public var attribute: String {
                rawValue + "Size"
            }
        }

        /// The look the theme is for, or `nil` for any.
        public let mode: Mode?

        /// The colors it sets.
        public let colors: [ColorName: Color]

        /// The text sizes it sets, each positive.
        public let textSizes: [SizeName: Int]

        /// The corners' radius it sets, zero or more, or `nil` to keep the host's.
        public let cornerRadius: Float?

        /// The spacing between characters it sets, or `nil` to keep the host's.
        public let fontSpacing: Float?
    }

    /// Parses and validates an appearance document, which must be UTF-8.
    public init(data: Data) throws {
        let appearance = try UIScriptParser.parseAppearance(data)
        try appearance.validate()
        self = appearance
    }

    /// Loads and validates an appearance document from a file URL.
    public init(contentsOf url: URL) throws {
        try self.init(data: Data(contentsOf: url))
    }

    init(
        version: Int,
        images: [String: UIScript.ImageResource],
        styles: [String: UIScript.Style],
        scrollBar: ScrollBar?,
        fonts: [String: UIScript.FontResource] = [:],
        themeFonts: ThemeFonts? = nil,
        themes: [Theme] = [],
        ignoredAttributes: [UIScript.IgnoredAttribute]
    ) {
        self.version = version
        self.images = images
        self.styles = styles
        self.scrollBar = scrollBar
        self.fonts = fonts
        self.themeFonts = themeFonts
        self.themes = themes
        self.ignoredAttributes = ignoredAttributes
    }

    private func validate() throws {
        try UIScript.validate(images: images, styles: styles)
        for (name, style) in styles {
            if let fontName = style.fontName, fonts[fontName] == nil {
                throw UIScriptError.unknownReference(owner: name, property: "font", reference: fontName)
            }
        }
        if let themeFonts {
            for (property, name) in [("default", themeFonts.default), ("monospace", themeFonts.monospace), ("title", themeFonts.title)] {
                if let name, fonts[name] == nil {
                    throw UIScriptError.unknownReference(owner: "Fonts", property: property, reference: name)
                }
            }
        }
        guard let scrollBar else {
            return
        }
        for (property, name) in [("up", scrollBar.up), ("down", scrollBar.down), ("thumb", scrollBar.thumb), ("track", scrollBar.track), ("slider", scrollBar.slider)] {
            if let name, images[name] == nil {
                throw UIScriptError.unknownReference(owner: "ScrollBar", property: property, reference: name)
            }
        }
    }
}
