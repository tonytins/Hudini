# ``NoticePanel``

### Showing a notice

Make one panel and keep it. Call ``show(title:message:)`` when there's something to say, as this does after the
player confirms:

@Snippet(path: "MapTools", slice: "confirm")

While `isOpen` is true, call ``update()`` in place of updating the game, and draw it last.
