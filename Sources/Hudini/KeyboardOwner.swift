/// Decides which layer of the screen has the keyboard, from what's plain about each: whether it shows, and
/// whether one of its controls has the keys. It knows nothing of windows, shells, or raylib.
struct KeyboardOwner {
    /// Something on the screen that can have the keyboard.
    enum Layer {
        /// A ``WindowManager``'s windows, which settle among themselves which one is in front.
        case windows
        /// The drawer under them.
        case drawer
        /// The shell under both.
        case shell
    }

    /// What a layer has to say for itself.
    struct Claim {
        let layer: Layer
        let isShowing: Bool
        /// Whether one of its controls has the keyboard, as after a click in a field.
        let hasFocus: Bool
        /// Whether everything else waits for it.
        var isModal = false
    }

    // The layer that had the keyboard when it was last settled.
    private var settled: Layer?

    /// Returns the layer that has the keyboard, or `nil` when none shows: a modal one, or else the one with a
    /// control that has the keys, or else the one in front.
    ///
    /// When two have such a control, it's the one further back. The player can only have clicked past the front
    /// one to reach it.
    ///
    /// - Parameter claims: The layers, front to back.
    static func layer(among claims: [Claim]) -> Layer? {
        let owner = claims.first { $0.isShowing && $0.isModal }
            ?? claims.last { $0.isShowing && $0.hasFocus }
            ?? claims.first { $0.isShowing }
        return owner?.layer
    }

    /// Returns whether a layer may use this frame's keys. One that has only just got the keyboard waits a frame, so
    /// the key that closed what was in front of it isn't also its own.
    func allows(_ layer: Layer, among claims: [Claim]) -> Bool {
        settled == layer && Self.layer(among: claims) == layer
    }

    /// Settles who has the keyboard, at the end of a frame.
    mutating func settle(among claims: [Claim]) {
        settled = Self.layer(among: claims)
    }

    /// Makes a layer wait again, since what it shows was replaced.
    mutating func forget(_ layer: Layer) {
        if settled == layer {
            settled = nil
        }
    }
}
