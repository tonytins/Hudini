import Foundation

extension UIScript {
    /// A drop-down menu for a global menu bar, as a desktop shows the focused app's menus along the
    /// top of the screen.
    ///
    /// A document's menus come from `<Menu>` elements, in ``UIScript/menus``. A host builds its own,
    /// such as an app or system menu, with ``UIScript/Menu/init(name:title:hotkey:role:entries:)``, and puts both
    /// in a ``MenuBar``, with ``UIScript/Menu/merging(_:into:)`` when its menus take a document's by role.
    public struct Menu: Equatable, Sendable {
        /// The host's standard menu a document's menu adds to.
        public enum Role: String, CaseIterable, Sendable {
            /// The menu for opening, saving, and closing documents.
            case file
            /// The menu for undo, the clipboard, and selection.
            case edit
            /// The menu for how things are shown.
            case view
            /// The menu for help and information about the app.
            case help
        }

        /// One line of a menu.
        public enum Entry: Equatable, Sendable {
            /// A choice.
            case item(MenuItem)
            /// A line between groups of items.
            case separator
        }

        /// The menu's name, unique in its document.
        public var name: String

        /// The text in the menu bar.
        public var title: String

        /// The letter or digit that opens the menu with Alt held, or `nil` for none. Matching
        /// ignores case.
        public var hotkey: Character?

        /// The host's standard menu this one adds to, or `nil` for a menu of its own.
        public var role: Role?

        /// The menu's items and separators, top to bottom.
        public var entries: [Entry]

        /// Creates a menu.
        ///
        /// Each parameter sets the property of the same name.
        public init(name: String, title: String, hotkey: Character? = nil, role: Role? = nil, entries: [Entry] = []) {
            self.name = name
            self.title = title
            self.hotkey = hotkey
            self.role = role
            self.entries = entries
        }

        /// The menu's items, leaving out its separators.
        public var items: [MenuItem] {
            entries.compactMap { entry in
                if case let .item(item) = entry { item } else { nil }
            }
        }

        /// The role a menu takes when merged: its `role`, or the role its title names exactly,
        /// such as `Edit`.
        var mergingRole: Role? {
            role ?? Role.allCases.first { $0.rawValue.capitalized == title }
        }

        /// Returns a menu bar's menus for a host with menus of its own and a document in focus.
        ///
        /// The host's menus come first, then the document's. A document menu with a ``role``, or titled
        /// exactly `File`, `Edit`, `View`, or `Help`, joins the host menu with that role instead: its
        /// entries go first, then a separator, then the host's, and a host item gives way to a document
        /// item with the same shortcut. A document menu whose role no host menu has stays a menu of its
        /// own.
        ///
        /// - Parameters:
        ///   - document: The menus of the document in focus, such as the front window's.
        ///   - host: The host's own menus. Give each standard one its ``role``.
        /// - Returns: The menus for the bar, left to right.
        public static func merging(_ document: [Menu], into host: [Menu]) -> [Menu] {
            var merged = host
            for menu in document {
                guard let role = menu.mergingRole,
                      let index = merged.firstIndex(where: { $0.role == role }) else {
                    merged.append(menu)
                    continue
                }
                let shortcuts = Set(menu.items.compactMap(\.shortcut))
                let hostEntries = merged[index].entries.filter { entry in
                    guard case let .item(item) = entry, let shortcut = item.shortcut else {
                        return true
                    }
                    return !shortcuts.contains(shortcut)
                }
                let between: [Entry] = menu.entries.isEmpty || hostEntries.isEmpty ? [] : [.separator]
                merged[index].entries = menu.entries + between + hostEntries
            }
            return merged
        }
    }

    /// A choice in a menu.
    public struct MenuItem: Equatable, Sendable {
        /// The item's name, unique in its document. Choosing the item reports it.
        public var name: String

        /// The text in the menu.
        public var title: String

        /// The letter or digit that picks the item while its menu is open, or `nil` for none.
        /// Matching ignores case.
        public var hotkey: Character?

        /// The keys that pick the item from anywhere, or `nil` for none.
        public var shortcut: Shortcut?

        /// Creates an item.
        ///
        /// Each parameter sets the property of the same name.
        public init(name: String, title: String, hotkey: Character? = nil, shortcut: Shortcut? = nil) {
            self.name = name
            self.title = title
            self.hotkey = hotkey
            self.shortcut = shortcut
        }
    }

    /// A key combination that picks a menu item from anywhere, such as `Ctrl+Shift+S`.
    ///
    /// It always holds Ctrl or Alt, so typing into a text field never triggers one.
    public struct Shortcut: Hashable, Sendable, CustomStringConvertible {
        /// Whether Ctrl is held.
        public let control: Bool

        /// Whether Alt is held.
        public let alt: Bool

        /// Whether Shift is held.
        public let shift: Bool

        /// The letter or digit, uppercased.
        public let key: Character

        /// Creates a shortcut.
        ///
        /// - Parameters:
        ///   - control: Whether Ctrl is held.
        ///   - alt: Whether Alt is held.
        ///   - shift: Whether Shift is held.
        ///   - key: One ASCII letter or digit, in either case.
        /// - Returns: `nil` when the shortcut holds neither Ctrl nor Alt, or `key` isn't one ASCII letter
        ///   or digit.
        public init?(control: Bool = false, alt: Bool = false, shift: Bool = false, key: Character) {
            guard control || alt, Self.isLetterOrDigit(key) else {
                return nil
            }
            self.control = control
            self.alt = alt
            self.shift = shift
            self.key = Character(key.uppercased())
        }

        /// Reads a shortcut as the spec writes it: `Ctrl`, `Alt`, and `Shift` in any combination,
        /// each at most once and joined with `+`, then one letter or digit. Returns `nil` for
        /// anything else.
        public init?(_ text: String) {
            let parts = text.split(separator: "+", omittingEmptySubsequences: false).map(String.init)
            guard let last = parts.last, last.count == 1, let key = last.first else {
                return nil
            }
            let modifiers = parts.dropLast()
            guard Set(modifiers).count == modifiers.count,
                  modifiers.allSatisfy({ ["Ctrl", "Alt", "Shift"].contains($0) }) else {
                return nil
            }
            self.init(
                control: modifiers.contains("Ctrl"),
                alt: modifiers.contains("Alt"),
                shift: modifiers.contains("Shift"),
                key: key
            )
        }

        /// The shortcut as the spec writes it, such as `Ctrl+Shift+S`.
        public var description: String {
            ([control ? "Ctrl" : nil, alt ? "Alt" : nil, shift ? "Shift" : nil].compactMap { $0 } + [String(key)])
                .joined(separator: "+")
        }

        static func isLetterOrDigit(_ character: Character) -> Bool {
            character.isASCII && (character.isLetter || character.isNumber)
        }
    }
}
