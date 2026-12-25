# ``IconToolbar``

![A map of trees and flowers, with three round tools in the bottom-left corner. The first is chosen.](map-tools)

### A row of tools

The toolbar keeps nothing, so the game holds the chosen tool. Look for a press on it before the world gets one:

@Snippet(path: "MapTools", slice: "tools")

The game draws the icons, in the color it's handed:

@Snippet(path: "MapTools", slice: "draw")

In a window or a panel, use a `<Grid>` of buttons instead. See <doc:Laying-Things-Out>.
