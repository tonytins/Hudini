import Foundation

extension UIScript {
    /// A drop-down menu for a global menu bar, as a desktop shows the focused app's menus along the
    /// top of the screen.
    ///
    /// A document's menus come from `<Menu>` elements, in ``UIScript/menus``. A host builds its own,
    /// such as an app or system menu, with ``UIScript/Menu/init(name:title:hotkey:role:entries:)``, and puts both
    /// in a ``MenuBar``, with ``UIScript/Menu/merging(_:into:at:)`` when its menus take a document's by role.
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
        ///
        /// When a document's menu takes its title from a string table, this is the string's table
        /// and index, such as `UIText:12#1`, until a ``UIView`` resolves it in ``UIView/menus``.
        public var title: String

        /// The name of the `<String>` the title comes from, or `nil` for a literal title.
        public internal(set) var titleString: String?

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

        /// Where a document's menus of their own go among the host's.
        public enum Position: Equatable, Sendable {
            /// After all of the host's menus.
            case end
            /// Just before the host's menu with this name, such as a Window menu, or at the end
            /// when the host has no menu by that name.
            case before(menuNamed: String)
            /// Just after the host's menu with this name, such as an app or system menu, or at the
            /// end when the host has no menu by that name.
            case after(menuNamed: String)
        }

        /// Returns a menu bar's menus for a host with menus of its own and a document in focus.
        ///
        /// A document menu with a ``role``, or titled exactly `File`, `Edit`, `View`, or `Help`,
        /// joins the host menu with that role: its entries go first, then a separator, then the
        /// host's, and a host item gives way to a document item with the same shortcut. The
        /// document's other menus, including one whose role no host menu has, go at `position`,
        /// in document order.
        ///
        /// A desktop usually puts an app's menus between its own first menu and its standard ones:
        ///
        /// ```swift
        /// // PearOS, then the app's menus, then Window and Help.
        /// let menus = UIScript.Menu.merging(appMenus, into: desktopMenus, at: .before(menuNamed: "window"))
        /// ```
        ///
        /// - Parameters:
        ///   - document: The menus of the document in focus, such as the front window's.
        ///   - host: The host's own menus. Give each standard one its ``role``.
        ///   - position: Where the document's menus of their own go. By default, after the host's.
        /// - Returns: The menus for the bar, left to right.
        public static func merging(_ document: [Menu], into host: [Menu], at position: Position = .end) -> [Menu] {
            var merged = host
            var ownMenus: [Menu] = []
            for menu in document {
                guard let role = menu.mergingRole,
                      let index = merged.firstIndex(where: { $0.role == role }) else {
                    ownMenus.append(menu)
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
            let insertion: Int? = switch position {
            case .end: nil
            case let .before(name): merged.firstIndex { $0.name == name }
            case let .after(name): merged.firstIndex { $0.name == name }.map { $0 + 1 }
            }
            merged.insert(contentsOf: ownMenus, at: insertion ?? merged.endIndex)
            return merged
        }

        /// Returns the menus with hotkeys that never clash: each menu's differs from every other
        /// menu's, and each item's from every other item's in its menu.
        ///
        /// Every menu and item gets a hotkey: its own if that's free, or else the first free letter
        /// or digit of its title. One with none free goes without, rather than share. Use it on
        /// menus a host builds or merges, which a document's checks never see, and on titles that
        /// come from string tables, so a translated title still has a letter to underline.
        ///
        /// - Parameters:
        ///   - menus: The menus, left to right.
        ///   - settlingLast: The names of menus that choose after the others, such as a system menu
        ///     whose title the player chose, so the menus with fixed titles keep the letters people
        ///     learn.
        /// - Returns: The menus in the same order, with their hotkeys settled.
        public static func withUniqueHotkeys(_ menus: [Menu], settlingLast: Set<String> = []) -> [Menu] {
            var menus = menus
            let order = menus.indices.filter { !settlingLast.contains(menus[$0].name) }
                + menus.indices.filter { settlingLast.contains(menus[$0].name) }
            var takenMenus: Set<String> = []
            for index in order {
                menus[index].hotkey = freeHotkey(for: menus[index].title, preferring: menus[index].hotkey, taken: &takenMenus)
                var takenItems: Set<String> = []
                for entry in menus[index].entries.indices {
                    guard case var .item(item) = menus[index].entries[entry] else {
                        continue
                    }
                    item.hotkey = freeHotkey(for: item.title, preferring: item.hotkey, taken: &takenItems)
                    menus[index].entries[entry] = .item(item)
                }
            }
            return menus
        }

        // The preferred hotkey if it's free, then each letter or digit of the title in turn. Taken
        // ones are kept lowercased as strings, the way the bar compares them.
        private static func freeHotkey(for title: String, preferring preferred: Character?, taken: inout Set<String>) -> Character? {
            let candidates = (preferred.map { [$0] } ?? []) + title.filter(Shortcut.isLetterOrDigit)
            guard let free = candidates.first(where: { !taken.contains($0.lowercased()) }) else {
                return nil
            }
            taken.insert(free.lowercased())
            return free
        }
    }

    /// A choice in a menu.
    public struct MenuItem: Equatable, Sendable {
        /// The item's name, unique in its document. Choosing the item reports it.
        public var name: String

        /// The text in the menu.
        ///
        /// When a document's item takes its title from a string table, this is the string's table
        /// and index, such as `UIText:12#2`, until a ``UIView`` resolves it in ``UIView/menus``.
        public var title: String

        /// The name of the `<String>` the title comes from, or `nil` for a literal title.
        public internal(set) var titleString: String?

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
