import Foundation
import Raylib

/// The font Hudini carries, Figtree, so a game's text reads well before it has a font of its own.
///
/// An ``InterfaceTheme`` without a font draws in it, and there's nothing to load. To use it for your own
/// drawing, load it as you would your own: after `InitWindow`, keeping it until just before
/// `CloseWindow`.
///
/// ```swift
/// let text = BuiltInFont.text.load()
/// let title = BuiltInFont.title.load()
/// let theme = InterfaceTheme(font: text, titleFont: title, fontSpacing: 0)
/// // ...
/// for font in [text, title].compactMap({ $0 }) { UnloadFont(font) }
/// CloseWindow()
/// ```
///
/// Figtree is by Erik Kennedy, under the SIL Open Font License 1.1. A game can ship and sell with it.
/// The license is in `Sources/Hudini/Figtree-OFL.txt`, and the font's own data names it.
public enum BuiltInFont: Sendable, CaseIterable {
    /// Figtree Medium, for ordinary text.
    case text
    /// Figtree Bold, for window titles, headings, and values.
    case title

    /// The largest size ``load(size:)`` makes letters at. Twice this wouldn't fit the largest texture
    /// some graphics cards take.
    static let largestSize = 128

    /// Loads the font, or returns `nil` before `InitWindow` or when raylib can't make it. The caller
    /// owns it, and unloads it with `UnloadFont`.
    ///
    /// It has the letters of most Western and Central European languages, and common punctuation.
    /// raylib draws a question mark for anything else.
    ///
    /// - Parameter size: The size the letters are made at, in pixels, up to 128. Text drawn smaller
    ///   stays smooth. Use a larger one for an ``InterfaceScale``, such as `scale.factor * 28`.
    @MainActor
    public func load(size: Int = 28) -> Font? {
        // raylib makes a texture for the letters, which crashes without a window.
        guard IsWindowReady(), size > 0 else {
            return nil
        }
        let bytes = [UInt8](data)
        let characters = Self.characters
        var font = LoadFontFromMemory(".ttf", bytes, bytes.count, min(size, Self.largestSize), characters, characters.count)
        // raylib gives its own font back when it can't read one, which isn't the caller's to unload.
        guard IsFontValid(font), font.texture.id != GetFontDefault().texture.id else {
            return nil
        }
        // Without mipmaps, thin strokes such as an "l" drop out when text is drawn smaller.
        GenTextureMipmaps(&font.texture)
        SetTextureFilter(font.texture, .trilinear)
        return font
    }

    // What themes without a font draw in, by cut and size. A `nil` is a font raylib couldn't make,
    // kept so it isn't tried again every frame.
    @MainActor private static var loaded: [Cut: Font?] = [:]
    @MainActor private static var loadedAt = 0.0
    @MainActor private static var loadedBeside: UnsafeMutablePointer<Rectangle>?

    private struct Cut: Hashable {
        let font: BuiltInFont
        let size: Int
    }

    /// The font themes share, made large enough for the current ``InterfaceScale``, or `nil` without a
    /// window. Hudini owns it, and closing the window frees it with everything else on the graphics
    /// card.
    @MainActor
    static func shared(_ cut: BuiltInFont) -> Font? {
        guard IsWindowReady() else {
            loaded = [:]
            return nil
        }
        // A game that closes its window and opens another leaves these fonts pointing at textures that
        // are gone. raylib's clock starts over with each window, and its own font is made again.
        let now = GetTime(), beside = GetFontDefault().recs
        if now < loadedAt || beside != loadedBeside {
            loaded = [:]
        }
        loadedAt = now
        loadedBeside = beside
        let key = Cut(font: cut, size: min(28 * Int(InterfaceScale.current.factor.rounded(.up)), largestSize))
        if let font = loaded[key] {
            return font
        }
        let font = cut.load(size: key.size)
        loaded[key] = .some(font)
        return font
    }

    /// The font's file.
    var data: Data {
        let text = switch self {
        case .text: FigtreeData.medium
        case .title: FigtreeData.bold
        }
        return Data(base64Encoded: text, options: .ignoreUnknownCharacters) ?? Data()
    }

    // ASCII, Latin-1, and Latin Extended-A, then dashes, quotes, a bullet, an ellipsis, the euro, the
    // trademark sign, arrows, and the minus sign.
    static let characters: [Int32] = (Array(0x20...0x7E) + Array(0xA0...0x17F)).filter { !missing.contains($0) } + [
        0x2013, 0x2014, 0x2018, 0x2019, 0x201A, 0x201C, 0x201D, 0x201E, 0x2022, 0x2026, 0x2039, 0x203A,
        0x20AC, 0x2122, 0x2190, 0x2191, 0x2192, 0x2193, 0x2212,
    ]

    // What Figtree leaves out of those ranges. raylib logs a warning when asked for a letter a font
    // doesn't have.
    private static let missing: Set<Int32> = [
        0xAD, 0x114, 0x115, 0x128, 0x129, 0x12C, 0x12D, 0x138, 0x13F, 0x140, 0x149, 0x14E, 0x14F, 0x162,
        0x163, 0x166, 0x167, 0x168, 0x169, 0x17F,
    ]
}
