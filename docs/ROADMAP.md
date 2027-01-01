# Hudini Roadmap

Hudini is a Swift interface library for games using raylib. It aims to make
game interfaces easier to describe and compose without hiding raylib. The games built
on it are small operating systems in their own right, as VentureOS, a hobby one,
showed by sharing Hudini's format. So what goes in is what an interface like that is
expected to have, with what the games ask for first.

Hudini grew out of CityLimits, a city builder whose windows outgrew the code that
ran them. Along the way it became a showcase for interfaces inspired by The Sims
Online, and the foundation for Simburbia. Both directions shape it: CityLimits
sets what windows have to do, and TSO's interfaces test how much a document can
describe.

The demo is the proving ground for a standalone, XML-based interface
description. The first concrete target is a small chat dialog based on TSO's
UIScript examples; the larger breadth target is a 1024-wide live mode panel
from the same set. These are references for original implementations, not a
goal of reproducing TSO's code or runtime.

The demo's longer-term goal is still a Sims-inspired HUD, based on the fourth
iteration of The Sims' interface. The chat window and live panel are stepping
stones toward it, so components the demo does not currently show remain part of
the library.

Milestones are named after big cats, the first ones after Mac OS X's releases, as
inspiration only. They are
ordered stages, not promises to implement every behavior from the legacy
scripts. Stop when the outcomes below are met and Hudini can support both
examples through a small, reusable interface model and renderer. A `.uis`
reader is not required for this stopping point.

## Cheetah — Data-driven chat window

Prove that a standalone document can describe a small window and that the
demo can render it.

- [x] Add the initial typed UIScript model and validation.
- [x] Replace the demo's floating settings window with a chat-window preview
  loaded from a document.
- [x] Render initial history, a scrollbar, scroll buttons, and an entry
  field from document-described bounds and styles.
- [x] Keep the model and preview aligned as the smallest useful field set
  becomes clear.
- [x] Replace the remaining preview-only drawing with a focused reusable
  UIScript rendering path without turning the library into a general view
  framework.

## Puma — Usable chat controls

Turn the chat preview into a usable property-chat interface while keeping
game behavior in the host.

- [x] Draw and update the text field and message list through reusable Hudini
  code driven by the model.
- [x] Support click focus, text editing, and a typed submit event the host can
  handle.
- [x] Support wheel and arrow-button scrolling over host-provided chat content.
- [x] Keep the chat dialog at its declared size; defer resizing controls
  and edge-offset behavior while the host viewport may resize.
- [x] Keep content, actions, and chat-history state owned by the demo host;
  simulate resident replies in the example host.

## Jaguar — Live-panel breadth proof

Use the larger live-panel reference to test whether the same model and
renderer can describe a substantially different game interface.

- [x] Review the `livepanel1024` draft against the corresponding TSO
  live-panel UIScript.
- [x] Add only the reusable control or presentation features needed to render
  the panel's concrete layout: visuals, image-backed buttons with four states,
  disabled buttons, and regions the host draws into.
- [x] Provide representative host-owned data for the live panel in the demo.
- [x] Render the live panel from its document without special-casing its
  composition inside the renderer.
- [x] Compare the chat and live-panel examples to ensure they share the model
  without forcing a single layout or interaction pattern.

## Panther — Consolidate the UIScript foundation

Stop after the two examples validate the useful scope of Hudini's reusable
interface description and rendering support.

- [x] Move the format from JSON to XML, which allows comments, stays compact for
  hand-written interfaces, and sits closer to `.uis` for later conversion.
- [x] Document the format fields that both examples actually use.
- [x] Define clear validation and loading errors for unsupported or malformed
  documents.
- [x] Decide how older readers tell optional additions they may ignore from
  required features they must reject.
- [x] Keep controls, resources, and host data/actions clearly separated.
- [x] Add focused headless tests for decoding, validation, and layout. Rendering
  is exercised through the demo, and runtime checks beyond that belong to hosts.
- [x] Review public APIs and documentation for a small, understandable library
  surface.

### Stopping point

The roadmap is complete when:

1. The chat window and live mode panel both load from XML and render through
   reusable Hudini support.
2. The host can provide data and handle control events without embedding
   game-specific decisions in Hudini.
3. Unsupported or invalid documents fail clearly, and the implemented format is
   documented and tested.

Full TSO runtime compatibility, every control in the full TSO UIScript
collection, and a general-purpose layout engine are explicitly beyond this
stopping point unless real users or host-game needs justify them.

## Tiger — Reading `.uis` files

NSO, the game Hudini grew out of, will load TSO's `.uis` files, so Hudini reads
them into the same model. UIScript XML remains the friendlier format for writing
new interfaces.

The demo proves this without any TSO material. Its debug bar is an original file
in Maxis' format, based on the prototype interface behind NSO's debug bar, and it
needs no game install or assets. The roles are deliberately crossed: the
TSO-derived chat window and live panel are in Hudini's format, and the original
debug bar is in Maxis' format.

- [x] Write the debug bar as an original `.uis` file.
- [x] Read `.uis` syntax, scopes, shared properties, and case-insensitive names
  into the existing model.
- [x] Report what the model cannot represent instead of guessing or failing, and
  fail only on broken syntax.
- [x] Keep both `path` and `assetID` on images, and take missing sizes from images.
- [x] Add what the bar needs: edge-offset anchoring, text alignment, and selected
  buttons.
- [x] Show the bar in the demo, hidden until the pointer reaches the top of the
  screen or a new error arrives, and open a notice panel from its buttons.
- [x] Check the reader against a local copy of TSO's 88 `.uis` files where one
  exists, without committing them.

### Open questions

- **What do `alignment` values mean?** FreeSO confirms only `3`, which centers.
  Values `0`, `1`, `2`, `4`, and `5` appear in real files, so the reader reports
  them and leaves that text left-aligned. FreeSO also centers text with no
  `alignment`, which the reader does not yet follow.
- **What do the last two slices of a six-state image hold?** Six real files use
  `ImageStates=6`. Hudini draws the four known states from them.
- **Do positions in CST tables count from 0 or 1?** Hudini follows FreeSO and counts
  from 0, but the files lean the other way. The credits screen would settle it, but it
  needs a login and the game's servers are gone, so that takes a screenshot from when it
  was live. See [SwiftCST's specification](https://github.com/tonytins/swift-cst/blob/main/doc/CST.md#positions-wrapper) for this and
  its other unsettled rules.
- **How should sliders draw their images?** Most real sliders name an image, and
  two name a separate thumb image. Scroll bars now read TSO's gizmo slider image
  packed, track above and thumb below
  ([design note](design/2026-11-26-packed-scroll-bar.md)), and a horizontal slider
  would read it the same way across. `<Slider>` still draws a plain track and thumb
  until a game needs a `.uis` slider's art.

## Leopard — Control panels and object interfaces

In every Sims game, the root panel is the control panel, or UCP. It swaps between
modes, and in TSO the live panel also hosts an object's own interface, an
Extended Object Dialog or EOD. Some items in TSO's beta are remembered as opening
theirs in a separate window. TSO's EOD files declare no window size, so nothing in
a file decides this, and Hudini treats it as the host's choice.

Hudini provides the general parts and has no idea what an EOD is. The rules for
TSO's EOD frames belong to the game that uses them.

- [x] Keep `SetControlProperties` entries as settings game code reads by name, and
  draw nothing from them until the host asks.
- [x] Prove panel swapping and panels inside panels in the demo, using existing
  views at different origins. No container type turned out to be needed.
- [x] Draw tooltips, and add slider dragging with values, ranges, and orientation.
- [x] Add a progress bar control.
- [x] Let hosts place what a document leaves to game code with `setBounds(_:named:)`.
- [x] Add an original control panel to the demo with `IconToolbar` as its mode
  switcher, plus an original `.uis` stand shown in the live panel and in a window.

## Snow Leopard — Reading CST text

TSO's interfaces take their text from CST files, and the `.uis` files refer to
them by table and index. Hudini gets its own CST reader that works across TSO's
versions, based on what [swift-cst](https://github.com/tonytins/swift-cst) has
already learned. CST files are not known to appear in any other game.

- [x] Read CST files in the encodings real files use, loading each table once.
- [x] Read values by key, by the line above them, and by position, and follow
  references between tables.
- [x] Write the [format's specification](https://github.com/tonytins/swift-cst/blob/main/doc/CST.md), marking what is confirmed.
- [x] Offer a catalog that plugs into `resolveString` and reports missing text.
- [x] Find text in both install layouts.
- [x] Give the demo original CST files in place of its strings in code.
- [x] Check the reader against local copies of TSO's beta, base game, and New &
  Improved text, without committing them. Every string their `.uis` files use is found.

The reader and specification have since moved to swift-cst, which now reads every
version of TSO. Hudini's `CSTCatalog` wrapped it until 2026-11-25, when Simburbia had
moved to swift-cst's `UIText`; it's gone, and Hudini no longer depends on swift-cst.
Games read text with swift-cst directly through `resolveString`.

## Lion — Windows a game can run on

Give games a window manager, so open windows, dialogs, and their title bars stop
being hand-written in every game loop. CityLimits' windows set the requirements,
and VentureOS proved the design first.

- [x] Bring VentureOS's additions into the [UIScript spec](UISCRIPT.md), with menus
  and the sidebar as modules.
- [x] Read `<TextArea>`, `follows`, `font="monospace"`, and double-click `submitted`.
- [x] Let a `WindowFrame` wrap a view, with `<ToolbarItem>`, `<TitleField>`, and
  minimize.
- [x] Add a window manager: stacking, focus, dragging, minimizing, and modal
  windows that block what's behind them.
- [x] Show it in the demo: windows that stay open, and a modal one. The demo now
  opens on a menu with the TSO-style demo and a CityLimits-style one.
- [x] Let styles name what a color or size is for, so documents follow the theme:
  color roles, size roles, and `dark` twins, from VentureOS's draft.
- [x] Resize a window by a grip in its corner when its document says `resizable`,
  as VentureOS does.
- [x] Hand the UIScript spec to VentureOS, which needs more of it than a game does,
  and read the subset a game needs. The old module names in `requires` still read.
- [x] Follow VentureOS's scroll bars and value slider: lists and text areas scroll by
  bars of their own, `<Slider>` only chooses a value, with `step`, `committed`, and
  the keyboard, and scroll sliders and buttons are refused. Text fields and areas
  follow `alignment`.
- [x] Let windows share an appearance: images, styles, and scroll bar art in one
  document the game loads, which a window overrides by name, as The Sims Online's
  windows shared their scroll bar art.
- [x] Name fonts in the appearance: the theme's default and monospace fonts, and
  fonts for shared styles, so games stop naming font files in Swift. The demo draws
  its Sims windows in Comic Neue.

## Mountain Lion — Tabs and sidebars

Let a window switch between sets of its controls with no code of the game's.
CityLimits' city panel has City, Ordinances, and Neighbours on its toolbar, and
they act as tabs. VentureOS's sidebar of panes does the same down a window's side.
Tabs and panes are separate elements, so a toolbar and a sidebar can never switch
the same controls. Grids join them: VentureOS's `<Grid>` chooses one of a set of
pictures, colors, or tiles, as a palette or a picker does.

- [x] Add `<Tab>`, which a toolbar item switches, to VentureOS's
  [UIScript spec](uiscript/UIX.md#tabs),
  and read it, with `<Sidebar>` and `<Pane>`. A view shows the first of each.
- [x] Switch tabs when their toolbar items are pressed.
- [x] Draw a sidebar of panes beside a window's content, and switch panes from its
  rows.
- [x] Show it in the CityLimits demo: the city panel's City, Ordinances, and
  Neighbours tabs.
- [x] Read VentureOS's
  [`<Grid>` and `<Item>`](uiscript/UIX.md#grid),
  and draw grids of pictures, colors, and plain tiles that wrap, scroll, and choose
  one, reporting the chosen item's name. Since 2026-12-10, a grid holds controls
  in place of items, and lays them out without scrolling or choosing.
- [x] Show it in the CityLimits demo: the tool palette is a grid, with the zones as
  circles in their map colors.

## Lynx — Editors, desktops, and menus

Pick up what Hudini's users have run into since Mountain Lion. Depot needs to find a
grid's items. Distro Tycoon 2 is a desktop, so its windows have to stay clear of its
menu bar and dock, and it needs the global menu bar VentureOS's spec describes, even
as the only game that does. Stacks of controls are left for later.

- [x] Let editors find a grid's items: `ItemGrid.cell(of:in:)` and
  `scroll(toShow:in:)`, for Depot's frame map. Removed with `ItemGrid` on
  2026-12-10: a grid's controls have bounds of their own.
- [x] Give the window manager a work area the host sets, so windows open and drag
  between the panels, as VentureOS's do.
- [x] Show it in the CityLimits demo: windows stay above the status bar.
- [x] Draw a global menu bar from Swift, and read VentureOS's
  [`<Menu>`](uiscript/UIX.md#menus)
  into it, merging the focused window's menus. Submenus and status items wait for a
  game that needs them.
- [x] Show it in a third demo, PearOS: a pretend desktop whose bar follows the window
  in front.
- [x] Document the library with DocC: a catalog, and comments rewritten for it.

## Ocelot — Menus wherever a game wants them

Follow up on the menu bar now that Distro Tycoon 2 runs on it, and before Depot
designs menus. Menus come from string tables like the rest of a game's text, a host
can test its menu handling without a window, and a game without a global menu bar
can show a document's menus inside its windows instead, as Windows does. The host
chooses, which lets a game build a desktop of either style, or a management sim
treat the global bar as its application's menu.

- [x] Let hosts drive and measure the bar in tests, find where an open menu sits, and
  let drop-downs reach past a bar narrower than they are.
- [x] Read menu and item titles from string tables, keep hotkeys unique, and choose
  where merged menus go.
- [x] Show a document's menus in its window's own menu bar when the host asks.
- [x] Show it in a fourth demo, Opal 3.1: a desktop whose windows each have a menu bar.
- [x] Read `<StatusItem>` buttons into the bar, and let hosts style the drop-down,
  label shortcuts, and check one item of a group.
- [x] Read the theme's colors, text sizes, and corners from an appearance's
  `<Theme>`, for any look or only light or dark, so a game such as Depot can drop
  its themes from Swift. PearOS reads its light and dark looks this way.
- [x] Document it, and hand off to Distro Tycoon 2 and Depot.

## Bobcat — Forms and settings

CityLimits is redesigning its settings window and using more forms, and ran into what
Hudini's controls couldn't do yet.

- [x] Paste, copy, and cut in text fields, text areas, and edited titles. Checked with
  the X clipboard in the demo on Linux; Command on macOS hasn't been tried by hand.
- [x] Drag a window by its selected tab, so a title bar full of tabs can be grabbed.
  Checked by dragging the CityLimits demo's city panel.
- [x] Add `<Checkbox>`, with drawn or image boxes. The CityLimits demo's ordinances use
  it, and checked it with clicks and Space.
- [x] Submit controls together with `<Form>`, by Enter, its button, or a double-click in
  a list. PearOS's Notes, the chat window, and Move Lot use it, and checked it with
  clicks and keys on Linux.

## Serval — Windows that fit their words

CityLimits is splitting its Meet window into advisors, petitions, and opinions, whose
words come from the game, its mods, and its players. No document knows how long they
are.

- [x] Wrap or shorten text wider than its control with `overflow`. The CityLimits demo's
  confirm window and status bar use it, and checked it on Linux.
- [x] Show pictures the game supplies in buttons and visuals. The CityLimits demo's
  petition window shows portraits, checked on Linux.
- [x] Open a window over another, which waits for it while the game goes on. The petition
  window opens opinions this way, and checked dragging, minimizing, and closing on Linux.
- [x] Lay controls out in rows and columns with `<HStack>` and `<VStack>`, sized by
  their words. The petition and its opinions use them, and checked them on Linux with
  long and short words.
- [x] Say where a list's rows are in a snapshot. Checked by tests that click where it says.
- [x] Show them in the CityLimits demo: a list of who's waiting opens a petition, and an
  advisor's opinion opens over it. Checked with clicks on Linux.

## Caracal — Choices, keys, and room to read

CityLimits went looking for friction and for who it leaves out, and found what only
Hudini can fix: a list to pick from inside a window, playing without a mouse, and
larger text. The [design note](design/2026-12-24-popup-and-box.md) covers the first two
items.

- [x] Put a `<Box>` behind what belongs together, with a place of its own or around a
  stack, and let a `<Panel>` draw its own background. The CityLimits demo's city panel,
  opinions, and status bar use them, checked on Linux.
- [x] Pick from a pop-up list, which can leave its window, with the mouse or the keyboard.
  The CityLimits demo's ordinances have levels to pick, checked with clicks and keys on
  Linux.
- [x] Name a form's default and cancel buttons, which Enter and Escape press. The
  CityLimits demo's questions, budget, and opinions have them, checked with keys on Linux.
  See the [design note](design/2026-12-24-default-and-cancel-buttons.md).
- [x] Move between controls with Tab, press buttons, and choose from lists with the arrows. Checked
  with keys on Linux, in the CityLimits demo's budget, questions, and petitions. See the
  [design note](design/2026-12-24-tab-between-controls.md).
- [x] Scroll a page of controls, with the wheel, its bar, or the keyboard. The CityLimits
  demo's settings are one, checked with clicks, the wheel, and keys on Linux. See the
  [design note](design/2026-12-24-scrolling-pages.md).
- [x] Draw the whole interface larger, for people who can't read small text. The CityLimits
  demo's settings have a text size, checked with clicks, keys, and resizing on Linux. See
  the [design note](design/2026-12-24-interface-scale.md).

## Margay — A look worth starting from

What a game gets before it chooses anything should show how a good interface is put
together: one thing leads, what's chosen is filled, and color means something. The
[design note](design/2026-12-24-default-look.md) has the rules and what each game will see.

- [x] Carry a font, draw window titles in one of their own, and name colors for good and bad
  news. The CityLimits demo's titles are bold this way, checked on Linux with the built-in
  font beside it.
- [x] Tell the front window from the ones behind, fill what's chosen, and show which keys
  press a window's buttons. Checked in all four demos on Linux, with keys and clicks in the
  CityLimits demo's budget.
- [x] Make slate the default look, with a light twin and ready-made styles. Tests hold every
  pair of colors in both to a contrast of 4.5, and both were checked on Linux beside the
  mock-ups, at 100% and 200%.
- [x] Give the demo's menu the default look, dark or light, and its Sims style a look of its
  own, and let what matters lead in the CityLimits style's budget and city panel. Checked on
  Linux in every scene, and with keys and clicks in the menu, the Sims style's chat, modes,
  and Find a Lot, and the city's budget and tools.

## Kodkod — Documentation to learn from

Every type is documented, but nothing takes a newcomer from an empty package to a game. The
[design note](design/2026-12-24-documentation.md) has the plan for the documentation site.

- [x] Give the site an introduction with pictures, group every type and the main types' members by
  what they're for, and write [Getting Started](https://tonytins.github.io/Hudini/documentation/hudini/getting-started/).
  Its code compiles with the library, and the guide was followed in a fresh package.
- [x] Move the guides from the README and [UISCRIPT.md](UISCRIPT.md) to the site, and add the ones
  that are missing. Their programs compile with the library and ran on Linux, where the pictures come
  from, and a test reads every XML example.
- [x] Teach Hudini with [a tutorial](https://tonytins.github.io/Hudini/tutorials/hudini/) that builds
  a lemonade stand. `Scripts/build-tutorial.sh` compiles its every step, and its pictures are of those
  steps, played on Linux.
- [x] Give each demo and the finished stand a page that says what it teaches, and the main types
  examples. The examples compile with the library, and a test finds each sample's code in its files.

## Oncilla — A document for the whole screen

A main menu, a desktop, and a HUD aren't windows, so games draw and click them by hand. A `<Shell>` is
the window at the very back: it takes the whole screen, and windows open over it. The
[design note](design/2026-12-24-shell.md) has the plan.

- [x] Center things across and down a window, and align a button's words. Checked by tests, and on
  Linux at three window sizes.
- [x] Read `<Shell>`, with a window's tabs, toolbar items, sidebar, and menus. Checked by tests, and
  a modal shell and a HUD with keys and clicks on Linux.
- [x] Run one in `WindowManager`, under its windows: its input, menus, and the room it leaves them.
  Checked by tests, and with a mouse and keys on Linux, windows and a modal window over it.
- [x] Show a main menu and credits in the CityLimits demo, and make PearOS's desktop a shell.
  Checked with a mouse and keys on Linux, and PearOS looks as it did before.
- [x] Write its guide, and hand off to CityLimits, Distro Tycoon 2, and Depot. The games' code and
  Depot's renderer were built against it in copies: shells break nothing in them.
- [x] Find things by name without searching the document, for CityLimits' long pages. A page of 64
  mods took 78 ms a frame to update and draw on Linux in Release and takes 14, with everything
  in the same place.
- [x] Let a game draw the background of a shell's bar, for Distro Tycoon 2's gloss. Checked on Linux in
  PearOS, light and dark.

## Manul — Drawers

A panel that slides in from the side of the screen while the game goes on beside it, for CityLimits'
milestones first. The [design note](design/2026-12-26-drawer.md) has the plan.

- [x] Take the rule for who has the keyboard out of `WindowManager`, so a drawer is one more layer
  rather than one more case. Checked by tests, and with a mouse and keys on Linux, where a shell and
  its windows did the same before and after.
- [x] Read `<Drawer>`, with a window's tabs and toolbar items. Checked by tests.
- [x] Run one in `WindowManager`, over the shell and under the windows. Checked by tests, and with a
  mouse and keys on Linux, over a game and over a HUD shell, with a window and a modal one above.
- [x] Slide it in and out, with a handle that closes it and a background the game can draw. Checked by
  tests, and with a mouse and keys on Linux, slowed down to see it on its way.
- [x] Show drawers in the CityLimits demo, one of them with tabs, and write the
  [guide](https://tonytins.github.io/Hudini/documentation/hudini/adding-a-drawer/). Milestones opens by
  itself when the city earns something, and Meet opens petitions over it. Checked with a mouse and keys on
  Linux.
- [x] Share the bar of a drawer evenly between its tabs. Checked by tests, and drawn on Linux.
- [x] Bring the tutorial's lemonade stand into the demo, with a drawer for its pause menu that brings
  the stand's window back once it's closed, through `WindowManager.center`. Checked by tests, and with a
  mouse and keys on Linux, from the demo's menu and back to it.
- [x] Reach tabs and sidebar rows with Tab, and switch them with the arrow keys, in windows, shells, and
  drawers. Checked by tests, and with keys on Linux in all three.

## Jaguarundi — Scenes inside documents

An interface repeats itself: a row of icons, a card for each advisor, a desktop shown twice. Each copy is written out, and
changed by hand. A `<Scene>` is a part written once, which other documents place. The
[design note](design/2027-01-01-scenes.md) has the plan. Hudini stays an interface library: a scene holds controls, and
worlds and sprites are the game's.

- [x] Read `<Scene>`, a size and what's in it, and say what every document is with one value. Checked by tests, and drawn on
  Linux.
- [x] Place scenes in documents with `<Instance>`, with names and insides of their own. Checked by tests, and on Linux in
  stacks, grids, pages, and another scene, with clicks, typing, and Tab.
- [x] Let a scene say what can be set from outside with `<Property>`, and set it in the document or while the game runs.
  Checked by tests, and on Linux with one scene shown with different words, pictures, and styles, then changed as it ran.
- [x] Repeat an instance for each row the game gives it, in a stack or grid. Checked by tests, and on Linux with a scrolling
  list whose rows moved and went while one was typed in, a grid, and rows within rows. 64 rows take about as long to draw as 9.
- [x] Place a `.uis` file as a scene, and settle whether a scene needs to extend another. Checked by tests, and on Linux with the
  demo's own `.uis` files placed beside the same ones read alone. Distro Tycoon's desktops, made again from scenes, came out
  the same to the pixel, so `extends` is left out.
- [x] Let a box's style change, by name or with a `<Property>`. Checked by tests, and on Linux with the CityLimits demo's
  milestones, which now have one box for each card.
- [x] Rework the demos: the Sims demo's panels as scenes in one document, its stand placed from `.uis`, and rows for its scores,
  the opening menu, and CityLimits' neighbours. Checked on Linux, where every scene of them came out the same to the pixel,
  and with clicks, typing, and Tab.
- [x] Add a railway departure board to the demo, with rows that come, go, and change order. Its rules are checked by tests, and
  the board on Linux, with trains held, chosen, and leaving, by mouse and by keyboard.
- [x] Write the guide, [Reusing Parts With Scenes](https://tonytins.github.io/Hudini/documentation/hudini/reusing-parts-with-scenes/),
  and hand off to Depot, CityLimits, and Amtrak Status. Its code is compiled and its documents read by tests. CityLimits' and
  Amtrak Status' own tests pass with this Hudini, with no changes.

## Later

Pinned, not scheduled. What a game asks for goes first.

- **A popup's rows, set in a scene.** A `<Property>` can't give a popup or a list its items, so a scene with one shows what
  its own file says. The CityLimits demo's ordinances need it.
- **An instance that grows with its words.** A scene keeps the size it's placed at, so one whose text wraps has to leave
  room. The CityLimits demo's milestones and advisors need it.
- **Submenus.** The [spec](uiscript/UIX.md#menus) has them, a `<Menu>` inside another, and
  Hudini refuses them until `MenuBar` shows them.
