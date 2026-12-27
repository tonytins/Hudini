/// How far in something is that slides in and out, from 0 to 1. It knows nothing of what slides.
struct DrawerSlide {
    // The longest step one frame takes, so a frame that was held up, as by loading, doesn't skip the slide.
    private static let longestStep: Float = 0.05

    // How much of the time has passed, which is even. What's seen starts and ends slowly.
    private var elapsed: Float = 0

    /// How far in it is: 0 when it's out of sight, and 1 when it has arrived.
    var progress: Float {
        elapsed * elapsed * (3 - (2 * elapsed))
    }

    /// Moves it on by a frame. It can turn around at any point, and goes on from where it is.
    ///
    /// - Parameters:
    ///   - isEntering: Whether it's on its way in, rather than out.
    ///   - seconds: How long the frame took.
    ///   - duration: How long the whole way takes. With 0, or anything that isn't a time, it's there at once.
    mutating func advance(isEntering: Bool, by seconds: Float, over duration: Float) {
        guard duration > 0, duration.isFinite else {
            elapsed = isEntering ? 1 : 0
            return
        }
        let step = min(max(seconds, 0), Self.longestStep) / duration
        elapsed = min(max(elapsed + (isEntering ? step : -step), 0), 1)
    }
}
