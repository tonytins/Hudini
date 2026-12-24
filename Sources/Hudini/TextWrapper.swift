import Foundation
import Raylib

/// Wraps text into lines that fit a measured pixel width.
public enum TextWrapper {
    /// Wraps text into lines measured in the font Hudini carries, which a theme without a font of
    /// its own draws in.
    ///
    /// - Parameters:
    ///   - text: The text to wrap.
    ///   - fontSize: The text size, in pixels.
    ///   - maximumWidth: The widest a line may be, in pixels.
    /// - Returns: The lines, top to bottom.
    @MainActor
    public static func lines(for text: String, fontSize: Int, maximumWidth: Int) -> [String] {
        lines(for: text, maximumWidth: maximumWidth) { InterfaceTheme.standard.textWidth(of: $0, size: fontSize) }
    }

    /// Wraps text into lines no wider than a measure allows.
    ///
    /// Lines break between words. A word too wide for a whole line breaks between its characters. A
    /// single character always takes a line, even if it does not fit.
    ///
    /// - Parameters:
    ///   - text: The text to wrap.
    ///   - maximumWidth: The widest a line may be.
    ///   - width: Measures a piece of text, in the same units as `maximumWidth`.
    /// - Returns: The lines, top to bottom.
    public static func lines(
        for text: String,
        maximumWidth: Int,
        measuredBy width: (String) -> Int
    ) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in text.split(whereSeparator: \.isWhitespace).map(String.init) {
            let longer = line.isEmpty ? word : "\(line) \(word)"
            if width(longer) <= maximumWidth {
                line = longer
                continue
            }
            if !line.isEmpty {
                lines.append(line)
            }
            var remaining = Array(word)[...]
            while true {
                let fitting = fittingPrefixLength(of: remaining, maximumWidth: maximumWidth, width)
                if fitting == remaining.count {
                    break
                }
                lines.append(String(remaining.prefix(fitting)))
                remaining = remaining.dropFirst(fitting)
            }
            line = String(remaining)
        }
        if !line.isEmpty {
            lines.append(line)
        }
        return lines
    }

    /// Wraps each line of `text` as ``lines(for:maximumWidth:measuredBy:)`` does, keeping its line
    /// breaks and its empty lines.
    static func linesKeepingBreaks(for text: String, maximumWidth: Int, measuredBy width: (String) -> Int) -> [String] {
        text.split(separator: "\n", omittingEmptySubsequences: false).flatMap { paragraph -> [String] in
            let wrapped = lines(for: String(paragraph), maximumWidth: maximumWidth, measuredBy: width)
            return wrapped.isEmpty ? [""] : wrapped
        }
    }

    /// `text`, cut and ended with three dots when it's wider than `maximumWidth`. It's the dots alone
    /// when nothing else fits. They're periods, since a game's font may hold only ASCII.
    static func shortened(_ text: String, maximumWidth: Int, measuredBy width: (String) -> Int) -> String {
        guard width(text) > maximumWidth else {
            return text
        }
        let characters = Array(text)[...]
        func widthWithDots(_ kept: String) -> Int {
            width(kept + "...")
        }
        let fitting = fittingPrefixLength(of: characters, maximumWidth: maximumWidth, widthWithDots)
        let kept = String(characters.prefix(fitting))
        // The length is at least one character, whether or not that fits.
        return fitting == 1 && widthWithDots(kept) > maximumWidth ? "..." : kept + "..."
    }

    // The most characters from the start of `text` that fit, and at least one. It measures pieces not
    // much longer than a line, so a long word, such as a pasted key, doesn't stall the game.
    private static func fittingPrefixLength(
        of text: ArraySlice<Character>,
        maximumWidth: Int,
        _ width: (String) -> Int
    ) -> Int {
        func fits(_ length: Int) -> Bool {
            width(String(text.prefix(length))) <= maximumWidth
        }
        var fitting = 1
        var tooLong = 2
        while tooLong <= text.count, fits(tooLong) {
            fitting = tooLong
            tooLong *= 2
        }
        tooLong = min(tooLong, text.count + 1)
        while tooLong - fitting > 1 {
            let middle = (fitting + tooLong) / 2
            if fits(middle) {
                fitting = middle
            } else {
                tooLong = middle
            }
        }
        return fitting
    }
}
