# ``ConfirmPanel``

![A map of trees and flowers, dimmed behind a panel that asks: Pull up everything you've planted? Keep is filled, beside Clear.](map-confirm)

### Asking a question

Make one panel and keep it. Show it when there's something to ask:

@Snippet(path: "MapTools", slice: "ask")

Then update it each frame, before anything under it, act on the answer, and draw it last:

@Snippet(path: "MapTools", slice: "confirm")

Enter picks the filled button, which is the confirm button unless you say otherwise. This question loses something, so
its `defaultAnswer` is `.cancelled`: a stray Enter keeps the map. With a ``WindowManager``, a sheet asks over one window
instead, as <doc:Managing-Windows> shows.
