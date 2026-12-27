# Panels, Tabs, and Panes

Pin an interface to the screen's edge, and show one part of it at a time.

## Overview

Not everything is a window. A status bar or a control panel stays put, and what it shows changes with
what the player is doing.

@Row {
    @Column {
        ![A panel along the bottom of the screen with Live chosen, showing Maya's hunger and fun.](panels-live)
    }
    @Column {
        ![The same panel with Build chosen, showing Wall, Door, and Window buttons instead.](panels-build)
    }
}

### Pin a panel to an edge

Write `<Panel>` in place of `<Window>`, with the edge it belongs to:

```xml
<UIScript version="1">
  <Panel width="640" height="96" edge="bottom" style="bar"/>
  <Style name="bar" backgroundColor="panel" borderColor="border"/>

  <Button name="live" x="12" y="14" width="80" height="28" text="Live"/>
  <Button name="build" x="12" y="50" width="80" height="28" text="Build"/>
  <Region name="mode" x="108" y="0" width="520" height="96"/>
</UIScript>
```

With a `style`, Hudini fills the panel and draws a line along the side that faces the game. Without one,
draw a background yourself first. Each frame, stretch it across the screen and ask where it goes:

@Snippet(path: "Panels", slice: "update")

A panel isn't in a ``WindowFrame`` or a ``WindowManager``. Tell the manager what room is left, as
<doc:Managing-Windows> shows, so windows don't slide under it.

### Put one view inside another

A view doesn't care where it's drawn. The panel above has a `<Region>`, an empty place the game fills, and
draws the view for the current mode there:

@Snippet(path: "Panels", slice: "draw")

Keep one view for each mode, and update and draw only the one that shows. Call ``UIView/clearFocus()`` on
the one going away, so it doesn't keep the keyboard. The same view can go in a window instead, by
wrapping it in ``WindowFrame/init(view:title:maximumTitleLength:)``.

### Switch tabs from the title bar

When the parts live in one window, the document can switch them with no code at all:

```xml
<UIScript version="1">
  <Window width="300" height="90"/>

  <ToolbarItem name="cityTab" title="City" tab="city"/>
  <ToolbarItem name="newsTab" title="News" tab="news"/>

  <Tab name="city">
    <Text name="people" x="16" y="16" width="268" height="20"
          style="heading" text="400 people"/>
  </Tab>
  <Tab name="news">
    <Text name="headline" x="16" y="16" width="268" height="20"
          text="Local pigeon elected"/>
  </Tab>
</UIScript>
```

A press on a tab still reports ``UIView/Event/pressed(control:)``, for a window that wants to know.
``UIView/selectedTab`` says which one shows, and ``UIView/setSelected(_:named:)`` with its toolbar item
switches to it.

### Switch panes from a sidebar

With more parts than fit in a title bar, list them down the side:

```xml
<UIScript version="1">
  <Window width="300" height="160"/>

  <Sidebar name="sections" width="120"/>
  <Pane name="sound" title="Sound">
    <Checkbox name="music" x="16" y="16" width="268" height="24"
              text="Music"/>
  </Pane>
  <Pane name="controls" title="Controls">
    <Checkbox name="invert" x="16" y="16" width="268" height="24"
              text="Invert the camera"/>
  </Pane>
</UIScript>
```

The frame draws the sidebar and makes the window wider by it, so nothing in your document moves. Choosing
a row reports ``UIView/Event/selected(control:index:item:)`` with the pane's name as its `item`.
``UIView/selectedPane`` says which shows. Deselecting it with `setSelected` leaves only what's in no pane.
A view drawn without a frame has no sidebar.

The arrow keys switch both once Tab reaches them. See <doc:Working-Without-a-Mouse>.

Tabs and panes never show something you hid with ``UIView/setHidden(_:named:)``.

### Edit the title

A `<TitleField>` lets the player type in the title bar, such as to name a city. It reports `submitted` when
they press Enter, and puts the old text back on Escape. Set and read it by name, like any field.

The format has every rule for [panels](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#panel), the [title bar](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#title-bar), [tabs](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#tabs),
and [panes](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#panes).
