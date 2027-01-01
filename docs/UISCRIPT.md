# UIScript in Hudini

`UIScript` reads a document that describes one interface, and `UIView` builds, updates, and draws it. How to use
them moved to [the documentation site](https://tonytins.github.io/Hudini/documentation/hudini/) on 2026-12-24, where the
guides link to each type and their code is compiled.

The format has pages of its own here: [UIScript Extended](uiscript/UIX.md) for Hudini's `.uix`, and
[UIS.md](uiscript/UIS.md) for Maxis' `.uis`.

## Where it went

| What was here | Now in |
| --- | --- |
| <a id="using-a-document"></a>Using a document | [How a Frame Works](https://tonytins.github.io/Hudini/documentation/hudini/how-a-frame-works/) |
| <a id="scroll-bars-and-sliders"></a><a id="checkboxes"></a><a id="popups"></a>Scroll bars and sliders, checkboxes, popups | [Using Controls](https://tonytins.github.io/Hudini/documentation/hudini/using-controls/) |
| <a id="forms"></a>Forms | [Asking With Forms](https://tonytins.github.io/Hudini/documentation/hudini/asking-with-forms/) |
| <a id="keyboard"></a>Keyboard | [Working Without a Mouse](https://tonytins.github.io/Hudini/documentation/hudini/working-without-a-mouse/) |
| <a id="stacks"></a><a id="scrolling-pages"></a><a id="grids"></a><a id="boxes"></a>Stacks, scrolling pages, grids, boxes | [Laying Things Out](https://tonytins.github.io/Hudini/documentation/hudini/laying-things-out/) |
| <a id="panels"></a><a id="title-bars"></a><a id="panels-inside-panels"></a>Panels, title bars, panels inside panels | [Panels, Tabs, and Panes](https://tonytins.github.io/Hudini/documentation/hudini/panels-tabs-and-panes/) |
| <a id="menus"></a><a id="status-items"></a>Menus, status items | [Menus and Status Items](https://tonytins.github.io/Hudini/documentation/hudini/menus-and-status-items/) |
| <a id="styles"></a><a id="appearances"></a><a id="packed-art"></a><a id="themes"></a>Styles, appearances, themes, packed art | [Themes and Appearances](https://tonytins.github.io/Hudini/documentation/hudini/themes-and-appearances/) |
| <a id="fonts"></a>Fonts | [Using Fonts](https://tonytins.github.io/Hudini/documentation/hudini/using-fonts/) |
| <a id="drawing-the-interface-larger"></a>Drawing the interface larger | [Making Text Larger](https://tonytins.github.io/Hudini/documentation/hudini/making-text-larger/) |
| <a id="errors"></a><a id="platform-requirements"></a><a id="not-yet-supported"></a>Errors, platform requirements, not yet supported | [When Something Goes Wrong](https://tonytins.github.io/Hudini/documentation/hudini/when-something-goes-wrong/) |
| <a id="reading-cst-text"></a>Reading CST text | [Reading .uis Files](https://tonytins.github.io/Hudini/documentation/hudini/reading-uis-files/) |

Several windows are in [Managing Windows](https://tonytins.github.io/Hudini/documentation/hudini/managing-windows/), which the README had.

Drawers came later, in [Adding a Drawer](https://tonytins.github.io/Hudini/documentation/hudini/adding-a-drawer/), and scenes in
[Reusing Parts With Scenes](https://tonytins.github.io/Hudini/documentation/hudini/reusing-parts-with-scenes/).

## What Hudini reads

Hudini reads version 1 of the spec, all of it but submenus: a `<Menu>` inside
another is refused (`UIScriptError.unsupportedSubmenu`) until Hudini shows them.
Everything else, from the document rules to which values refuse a document, is as
the spec says. Where the spec leaves a choice to the host, Hudini:

- Draws a slim scroll bar in lists and text areas, inside the control.
- Reports a button's, checkbox's, and toolbar item's press when the pointer goes down.
- Draws a sidebar on the window's left.
- Accepts `menus`, `sidebar`, `shelf`, and `panes` in `requires`, the names of the
  old modules, which mean nothing (`UIScript.retiredFeatures`). Any other name
  refuses the document.

An element the spec dropped on 2026-12-10, `<Shelf>` or `<Item>`, is refused as an
unknown element whose message says it was removed (`UIScript.retiredElements`
lists them), and an attribute it dropped, such as a window's `subtitle`, is ignored
and listed.

Any other unknown attribute, such as a misspelled one, is listed in `ignoredAttributes` too.
[When Something Goes Wrong](https://tonytins.github.io/Hudini/documentation/hudini/when-something-goes-wrong/) shows how to log it.

## Change log

The spec's change log is in [UIScript Extended](uiscript/UIX.md#change-log),
including the changes made while VentureOS kept it. Changes to Hudini's reader:

- **2027-01-01:** `UIView.focus(named:)` takes the name of an instance or a row, whose first control then has the keyboard.
- **2027-01-01:** `UIView.setStyle(_:named:)` takes a box's name too, and a `<Property>` can set a box's `style`.
- **2027-01-01:** An `<Instance>` places a `.uis` file, and [everything in it can be set](uiscript/UIS.md#placing-a-uis-file), by
  property or by name. `ConversionNote.scene` says which file a note is about, and `conversionNotes` has those of every file
  a document places.
- **2027-01-01:** `repeats` on an `<Instance>`. `UIView.setRows(_:of:)` gives it `SceneRow`s, and a property that passes rows on
  takes `PropertyValue.rows`. `UIScript.repeaters` and `repeater(named:)` list them, and `Property.rowProperties` what each row can
  set. `Property.Kind` gains `rows`, and `UIScriptError` gains `repeatsOutsideStackOrGrid`.
- **2027-01-01:** A view spends less time each frame on a long page: it finds where only lists and text fields are as it reads
  input, and skips lines of text above or below what shows.
- **2027-01-01:** `<Property>` and `<Set>`. `UIView.setProperty(_:of:to:)` gives a property of a placed scene a
  `PropertyValue`, and `property(_:of:)` reads it back. `UIScript.properties` and `Instance.properties` list what can be set.
  `UIScriptError` gains `propertyOutsideScene`, `invalidPropertyName`, `invalidPropertyTarget`, `unknownProperty`,
  `propertySetTwice`, and `invalidPropertyValue`.
- **2027-01-01:** `<Instance>` places a scene. `UIScript(contentsOf:)` finds scenes beside the file, and
  `UIScript(data:appearance:loadScene:)` asks the game for them. `UIScript.instances` and `instance(named:)` list them,
  `IgnoredAttribute.scene` says which scene an attribute was in, and `UIView` leaves what's inside one alone when it's asked
  for by name. `UIScriptError` gains `noSceneLoader`, `unreadableScene`, `notAScene`, `recursiveScene`, `scenesTooDeep`,
  `tooManyParts`, `nestedByInstance`, `nameWithSlash`, and `inScene`.
- **2027-01-01:** `<Scene>` documents. `UIScript.role` says what a document is on the screen, and `panelEdge`, `panelStyle`,
  `drawer`, `shell`, and `statusItem` read from it, as they did. `UIScriptError` gains `notAllowedInScene` and
  `formKeyInScene`.
- **2026-12-31:** A picture given with `UIView.setImage` to a button whose document has an `image` no longer has the
  button's background and border behind it. `UIView.scrollOffset(named:)` and `setScrollOffset(_:named:)` read and set how
  far a page is scrolled. `WindowManager.keepsWindowsInWorkArea` keeps all of every window in the work area.
- **2026-12-26:** Tab stops at a frame's tabs and sidebar before its controls, and the arrow keys, Home,
  and End switch them, reporting what a click does. `UIView.focusedControl` is then the selected tab's
  toolbar item, or the selected pane, and a snapshot marks it with `isFocused`.
- **2026-12-26:** `WindowManager.center` moves an open window back to the middle of the work area.
- **2026-12-26:** a drawer's toolbar items share the width of its bar evenly.
- **2026-12-26:** `<Drawer>`, read into `UIScript.drawer`. A view alone doesn't draw a drawer's
  background or toolbar items, as for a window. `UIScriptError` gains `formKeyInDrawer` and
  `notAllowedInDrawer`, so a game that switches over every error adds them.
- **2026-12-26:** `WindowManager.openDrawer` runs a drawer over the shell and under the windows,
  in the room `workArea` leaves. Its toolbar items go in a bar across its top. It slides in and out
  over `drawerSlideTime`, and `drawerProgress` and `drawerBounds` say how far it has come. Its
  handle and Escape ask to close it. `WindowFrame.drawBackground` draws a background of the
  game's.
- **2026-12-24:** `WindowFrame.drawBarBackground` draws the background of a shell's bar in place of the
  theme's, under its menus and toolbar items.
- **2026-12-24:** finding something by name no longer searches the document, so a large one draws much
  faster. What it shows is the same.
- **2026-12-24:** `<Shell>`, read into `UIScript.shell`. A `UIView` draws its fill, and takes
  Tab and every click in a modal one. A view alone doesn't draw a bar or a sidebar, as
  for a window. `UIScriptError` gains `formKeyInShell`
  and `notAllowedInShell`, so a game that switches over every error adds them.
- **2026-12-24:** `WindowManager.showShell` runs a shell under the windows, with its bar, sidebar,
  and menus, and keeps windows clear of them. With `showsMenusInWindows` off, the front window's
  menus join the shell's bar. A `.uis` file or a `<Window>` document can be one too. Alt and a
  menu's letter no longer opens a menu that's disabled.
- **2026-12-24:** `centerOffsetX` and `centerOffsetY`, read into `UIScript.Frame`, and
  `alignment` on a `<Button>`. A button's `Control.alignment` is `.center` without one, where
  it was `.left` and did nothing. A button that already had an `alignment` now follows it.
  `UIView.fittingHeight(margin:)` leaves out what's centered down the window. `UIScriptError`
  gains `centerOffsetInScroll`, so a game that switches over every error adds it.
- **2026-12-24, breaking to look at:** window shadows fall below the window instead of
  spreading evenly around it, and windows behind the front one have a fainter one.
  `menuShadow` is soft and falls below too, where it was a hard-edged copy of the menu down
  and to the right.
- **2026-12-24, breaking to look at:** a theme's default look is new: slate, with an amber
  accent, 8-pixel corners, and the font Hudini carries in place of raylib's. Labels,
  `ButtonRow` and panel buttons, and fields are 14 pixels, where they were 16, 20, and 20,
  so fields are 26 pixels high without a size, not 32, and problems are 12, not 10.
  `InterfaceTheme.standardLight` is new. A game that sets its colors, font, and sizes keeps
  them. For the old font, pass `GetFontDefault()`.
- **2026-12-24, breaking to look at:** in every look, the button Enter presses and a ticked
  checkbox fill with the accent, checkbox corners are 4 pixels at most, and buttons
  answer the pointer. A theme with no `selectedItem` tints its panel with its accent.
- **2026-12-24:** the ready-made styles, `font="title"`, and `InterfaceTheme.page` with `page`
  on `<Theme>`. An appearance can't name a font `title` now. A game that switches over
  every `Typeface` or `ColorName` adds the new cases.
- **2026-12-24, breaking to look at:** every look changes how it draws. Windows behind the
  front one have faded titles, and the front one a shadow. Chosen tabs, sidebar rows,
  toolbar items, and buttons fill with the accent. Sliders are thin and filled up to the
  thumb, and scroll bars are slim, with no arrows, unless the appearance has a
  `<ScrollBar>`. Buttons show their keys once the keyboard is used. The `highlightedText`
  role is `accentText`, where it was `text`. A theme can set each color:
  see [Themes](#themes).
- **2026-12-24:** `UIView.setStyle(_:named:)`, `selectedBackgroundColor` on a `<Style>`, and
  `WindowFrame.isInFront`, which a `WindowManager` sets and a game that keeps its own windows
  sets itself. A document takes all its appearance's styles, and their fonts, rather
  than those it uses, so `loadFont` may be asked for more. `IconToolbar` gives `drawIcon`
  the selected icon's color, `chosenTabText`, which isn't always the accent now.
- **2026-12-24:** `good` and `warning` color roles, `InterfaceTheme.good`, `titleFont` with
  `title` on an appearance's `<Fonts>`, and `BuiltInFont`, a font Hudini carries. A game that
  switches over every `ColorRole` or `ColorName` adds the new cases. Nothing else changes.
- **2026-12-24:** `InterfaceScale` draws the whole interface larger, with
  `UIScript.FontResource.scaled(by:)` and `UIView.reloadFonts(_:)` to load its fonts to match.
  A game that doesn't use it sees no change.
- **2026-12-24:** `<Box>`, read into `UIScript.boxes`, and `style` on `<Panel>`, read into
  `panelStyle`. `UIView` draws both.
- **2026-12-24:** `<Scroll>`, read into `UIScript.scrolls`, with `UIView.scrollToTop(named:)`
  and `scrollIntoView(_:)`. `ControlSnapshot` gains `visibleBounds`. Tab now stops at logs
  and read-only text areas with more to show, and `focusedControl` can name one, or a
  scrolling page. Page Up and Page Down set `tookInput` when they scroll. `UIScriptError` gains
  `nestedScroll`, `bottomOffsetInScroll`, and `boxAcrossScroll`.
- **2026-12-24:** Tab and Shift+Tab move between controls, and `UIView.focusedControl` names the
  one with the keyboard. `tookInput` covers these keys, and a slider's and checkbox's too. A
  game that uses Tab leaves it alone while `tookInput` is set. A slider that's hidden now
  gives up the keyboard, as other controls did.
- **2026-12-24, breaking:** a selectable list keeps the keyboard once it's clicked, and the
  arrows, Home, End, and Enter are its until a press elsewhere. A game that uses those
  keys leaves them alone while `focusedControl` is set, and one that acts on `.selected`
  now hears it from the arrows too.
- **2026-12-24:** `default` and `cancel` on `<Form>`, read into `Form.defaultButton` and
  `Form.cancelButton`. `tookInput` covers them. `UIScriptError` gains
  `invalidFormButton` and `formKeyInPanel`.
- **2026-12-24, breaking:** `<Popup>`, with `PopupRow` and `UIView.setRows(_:named:)`.
  `WindowManager` and `UIView` gain `tookInput`. `UIScript.ControlType` and `ControlSnapshot.Kind`
  each gain a case, so a `switch` that lists them all needs it.
- **2026-12-22:** `ControlSnapshot.visibleRows` says which of a list's rows are in view,
  and where, so a tool can click one.
- **2026-12-22, breaking:** `<VStack>` and `<HStack>`, read into `UIScript.stacks`, and
  `UIView.fittingHeight(margin:)`. `Container` answers `layout(_:width:height:)` for
  everything it holds at once, in place of `placement(ofContentAt:in:)`. `UIScriptError` gains `placedStackContent`, `missingStackWidth`, and `stacksTooDeep`.
- **2026-12-22:** `WindowManager.open(_:over:handler:)` opens a sheet over another
  window. `WindowSnapshot` gains `parentIndex`, and `minimizedWindows` leaves sheets out.
- **2026-12-22, breaking:** `UIView.setImage(_:named:)` shows a picture the host
  supplies in a button or visual. `UIScript.Visual.image` is now optional, for a visual
  with no image of its own.
- **2026-12-22:** `overflow`, which wraps or shortens a control's text, and
  `InterfaceTheme.fitted(_:size:in:)` for text a host draws itself. `UIScriptError`
  gains `invalidOverflow(owner:value:)`.
- **2026-12-22, breaking:** `<Form>`, read into `UIScript.forms`, and
  `Event.submittedForm(form:texts:)`, which a `switch` over every `UIView.Event`
  needs a case for. Controls in no form report as they did.
- **2026-12-22:** A checkbox's `checkedImage` can come from an appearance, as its
  `image` could.
- **2026-12-22, breaking:** `<Checkbox>`, with `Event.toggled(control:isOn:)` and
  `UIView.focusedCheckbox`. `UIScript.ControlType`, `ControlSnapshot.Kind`, and
  `UIView.Event` each gain a case, so a `switch` that lists them all needs it.
- **2026-12-22, breaking:** A window drags by its selected tab's toolbar item, which no
  longer reports `.pressed`. Items without a `tab` report every press, as before.
- **2026-12-22:** Text fields, text areas, and edited titles paste, copy, and cut. A
  secure field only pastes. A long word with no spaces wraps without stalling.
- **2026-12-10, breaking:** Errors follow the spec Hudini keeps. `<Shelf>` and
  `<Item>` are refused with a message saying they were removed from UIScript, and
  `UIScript.retiredElements` lists them, replacing `elementsOutsideSubset`. The
  messages for a sidebar without panes, a status item holding anything, and a
  submenu say what the spec allows, rather than calling it outside Hudini's subset.
- **2026-12-10:** The spec is back in Hudini, as
  [UIScript Extended](uiscript/UIX.md), trimmed to what Hudini reads, with submenus
  kept for later. This page is now the guide for Swift hosts.
- **2026-12-10:** `Container`, which grids, tabs, and panes conform to: its `contents`,
  and `placement(ofContentAt:in:)`, which puts each one at its own frame, at a place in
  the container, or nowhere (`ContentPlacement`). `UIScript.containers` lists a
  document's by name, and `UIView` places and shows contents through them. Hiding a
  tab or pane by name now hides what it holds, as hiding a grid does.
- **2026-12-10, breaking:** A `<Grid>` holds controls in cells, in place of
  `<Item>`s, and is layout only. It takes `cellWidth` and `cellHeight` (was
  `itemWidth` and `itemHeight`); `titles` is gone. `<Item>` is no longer read.
  A grid doesn't scroll, and one whose controls don't fit is refused
  (`gridOverflow`). A control in a grid takes no position or size
  (`placedGridControl`). `ItemGrid`, `UIView.grid(named:)`,
  `gridPicture(named:)`, and `Event.submittedItem` are removed, along with the
  errors `itemOutsideGrid` and `emptyGridItem`. `Event.selected` keeps `item`,
  which sidebar panes report. `UIView.drawButton` lets a host draw a button's face
  itself, which is how a color swatch is drawn now.
- **2026-12-04:** Themes in appearances. An appearance reads `<Theme>`, with an
  optional `mode` of `light` or `dark`, into `Appearance.themes`: hex colors, text
  sizes, `cornerRadius`, and `fontSpacing`. `InterfaceTheme.withAppearance(_:mode:loadFont:)`
  applies them with the appearance's fonts. A second theme for the same mode is
  refused with `duplicateTheme`.
- **2026-12-04:** Status items that are buttons: a `<StatusItem>` root reads into
  `UIScript.statusItem`, and `MenuBar.statusItems` shows them at the bar's right end.
  One holding anything is refused (`unsupportedStatusItem`), where every status item
  was refused as outside the subset. Menus take the theme's `menuHighlight`,
  `menuHighlightedText`, and `menuShadow`, select one item of a group with
  `setSelected(_:inGroup:)`, and write shortcuts with `shortcutLabel`.
- **2026-12-04:** Menus inside windows. `WindowFrame.showsMenuBar` and
  `WindowManager.showsMenusInWindows` show a document's menus in a bar under the
  title bar, in the frame's `menuBar`, reporting a picked item as the view's
  `.pressed`. A menu title underlines a letter in the hotkey's own case first.

- **2026-12-04:** `string` on `<Menu>` and `<MenuItem>`, in place of `title`, names a
  `<String>` for the title, which `UIView.menus` resolves. `UIScript.Menu.merging(_:into:at:)`
  places a document's own menus before or after a host menu, and
  `UIScript.Menu.withUniqueHotkeys(_:settlingLast:)` settles hotkeys for menus a host
  builds. `MenuBar`'s input, `measure`, and drop-down bounds are public, and
  `dropDownArea` lets a drop-down reach past a bar narrower than it.

- **2026-12-04:** Menus. `UIScript` reads `<Menu>`, `<MenuItem>`, and
  `<MenuSeparator>`, nested or flat, into `menus`, without submenus, which are
  refused with `unsupportedSubmenu`. `UIView.menus` gives them to a host, `MenuBar`
  draws a global menu bar and handles its pointer and keyboard, and
  `UIScript.Menu.merging(_:into:)` joins a document's menus to the host's by role.
  `WindowManager.pressMenuItem(named:)` passes a picked item to the front window as
  a press. `<StatusItem>` now refuses a document as outside the subset, rather than
  as an unknown element.
- **2026-12-04:** `ItemGrid.cell(of:in:)` is public, and `scroll(toShow:in:)` is new,
  so an editor such as Depot can find and show a grid's items.
- **2026-11-26:** An appearance's `<ScrollBar>` takes `slider`, one image packing the
  track and the thumb as The Sims Online does, and then draws every part at its own
  size (`Appearance.ScrollBar.slider`). It refuses `thumb`, `track`, `thumbCap`, and
  `width` beside it.
- **2026-11-26:** `UIScript` reads `<Grid>` and `<Item>`, as the spec has had them
  since 2026-11-24, into a grid control's `grid`: its cell size, spacing, titles,
  and items. An item outside a grid is refused with `itemOutsideGrid`, and one with
  nothing to show with `emptyGridItem`. A grid in a tab or pane holds its items too,
  so elements now nest three deep there. A grid's item images and scroll bar come
  from an appearance as a list's do. `UIView` draws grids as `ItemGrid`s, from
  `grid(named:)`, and `gridPicture(named:)` gives a document image to a host's own
  items.
- **2026-11-26, breaking:** `UIView.Event.selected` gains `item`, a grid item's or
  pane's name, or `nil` for a list's item, and a grid's double-click reports the new
  `.submittedItem`. A host that matches `.selected(control:index:)` adds `item: _`,
  and one that switches over every event adds a case for `.submittedItem`.

- **2026-11-25:** Tabs and a sidebar of panes. `UIScript` reads `<Tab>`, `tab` on
  `<ToolbarItem>`, `<Sidebar>`, and `<Pane>` in both its forms, into `tabs` and
  `sidebar`. Pressing a tab's toolbar item switches tabs, and `selectedTab` says
  which is showing. A `WindowFrame` draws a sidebar of panes beside the view, at
  `viewBounds(in:)`, and its rows switch panes, reporting `.selected`; `selectedPane`
  says which is showing. Other sidebars are refused
  with `unsupportedSidebar`. A nested `<Menu>` is now refused as outside the subset,
  rather than as nesting.
- **2026-11-25:** Appearances hold fonts: `<Font>` files, `<Fonts>` in place of
  the theme's, and shared styles naming a font. `UIView` takes `loadFont` and
  reports `missingFonts`, and `InterfaceTheme.withFonts(from:loadFont:)` fills the
  theme. Error messages an appearance can cause too no longer begin "UIScript".
- **2026-11-25:** `CSTCatalog` and `CSTError` are gone, and Hudini no longer depends
  on SwiftCST. Games read `.cst` text with SwiftCST's `UIText` themselves.
- **2026-11-25:** Appearances: `Appearance`, read from `<Appearance>` documents,
  and `UIScript(contentsOf:appearance:)`, so windows share images, styles, and
  scroll bar art. A Hudini feature; the spec is unchanged.
- **2026-11-25:** Hudini follows the spec's changes of 2026-11-24 and 2026-11-25.
  Lists and text areas draw their own scroll bars, and a control with `scrolls` or
  `direction` refuses the document (`UIScriptError.retiredScrolling`), where it used
  to scroll a list by hand. `orientation` is skipped and listed. `<Slider>` takes
  `step` and reports `committed`, takes the keyboard when pressed, and runs bottom
  to top when it's tall. `<TextField>` and `<TextArea>` follow `alignment`. A
  document that scrolled a list with a slider or buttons drops them and widens the
  list into their room.

- **2026-11-20:** The spec moves to VentureOS, and Hudini reads a subset of it.
  `requires` accepts the old module names `menus`, `sidebar`, `shelf`, and `panes`,
  which mean nothing, so documents that name them read as before; the elements they
  named are refused as unknown elements, with a message saying they're outside the
  subset.
