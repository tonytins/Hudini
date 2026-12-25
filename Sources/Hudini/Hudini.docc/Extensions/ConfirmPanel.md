# ``ConfirmPanel``

![A map of trees and flowers, dimmed behind a panel that asks: Pull up everything you've planted? Clear is filled, beside Keep.](map-confirm)

### Asking a question

Make one panel and keep it. Show it when there's something to ask:

@Snippet(path: "MapTools", slice: "ask")

Then update it each frame, before anything under it, act on the answer, and draw it last:

@Snippet(path: "MapTools", slice: "confirm")

Enter picks the filled button, so keep the question to what can be done again. With a ``WindowManager``, a window
of your own can put the safe answer there instead, as <doc:Managing-Windows> shows.
