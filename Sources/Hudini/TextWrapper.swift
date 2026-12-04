import Foundation
import Raylib

/// Wraps text into lines that fit a measured pixel width.
public enum TextWrapper {
    /// Wraps text into lines measured with raylib's default font.
    ///
    /// - Parameters:
    ///   - text: The text to wrap.
    ///   - fontSize: The text size, in pixels.
    ///   - maximumWidth: The widest a line may be, in pixels.
    /// - Returns: The lines, top to bottom.
    @MainActor
    public static func lines(for text: String, fontSize: Int, maximumWidth: Int) -> [String] {
        lines(for: text, maximumWidth: maximumWidth) { MeasureText($0, fontSize) }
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
            var remaining = Substring(word)
            while remaining.count > 1, width(String(remaining)) > maximumWidth {
                let fitting = fittingPrefixLength(of: remaining, maximumWidth: maximumWidth, width)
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

    private static func fittingPrefixLength(
        of text: Substring,
        maximumWidth: Int,
        _ width: (String) -> Int
    ) -> Int {
        var length = text.count - 1
        while length > 1, width(String(text.prefix(length))) > maximumWidth {
            length -= 1
        }
        return length
    }
}
