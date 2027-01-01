# Using Controls

Fill a window's controls, and handle what the player does with them.

@Metadata {
    @PageImage(purpose: card, source: "controls", alt: "A window with a field, a list to pick from, a slider, and a checkbox.")
}

## Overview

A document names its controls, and your code uses the names.

![A window to start a new game, with a town name, a difficulty, a slider for funds, a checkbox for disasters, a list of maps, and a disabled Start button.](controls)

```xml
<UIScript version="1">
  <Window width="360" height="316"/>

  <Text name="title" x="16" y="14" width="328" height="20" style="heading"
        text="New game"/>

  <Text name="nameLabel" x="16" y="50" width="90" height="16" style="dim"
        text="Town"/>
  <TextField name="town" x="112" y="44" width="232" height="28"
             placeholder="Name your town"/>

  <Text name="levelLabel" x="16" y="88" width="90" height="16" style="dim"
        text="Difficulty"/>
  <Popup name="level" x="112" y="82" width="232" height="28"
         placeholder="Choose one"/>

  <Text name="fundsLabel" x="16" y="126" width="90" height="16" style="dim"
        text="Funds"/>
  <Slider name="funds" x="112" y="126" width="150" height="16"
          minValue="5000" maxValue="50000" step="5000"/>
  <Text name="fundsValue" x="274" y="126" width="70" height="16"
        style="value" alignment="right"/>

  <Checkbox name="disasters" x="112" y="152" width="232" height="24"
            text="Disasters"/>

  <Text name="mapLabel" x="16" y="190" width="90" height="16" style="dim"
        text="Map"/>
  <List name="maps" x="112" y="186" width="232" height="76"
        selectable="true"/>

  <Button name="start" x="244" y="274" width="100" height="28"
          style="primary" text="Start"/>
</UIScript>
```

The document says what's there. What only the game knows, such as which maps exist, it fills in.
Here `document` is the URL of the file above:

@Snippet(path: "Controls", slice: "setup")

Then each frame, handle what comes back:

@Snippet(path: "Controls", slice: "events")

The [format's guide to controls](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#controls) lists every element and attribute.

### Know what each one reports

| Control | Reports | Read it with |
| --- | --- | --- |
| `<Button>` | ``UIView/Event/pressed(control:)`` as the mouse goes down | |
| `<Checkbox>` | ``UIView/Event/toggled(control:isOn:)`` | ``UIView/isSelected(named:)`` |
| `<TextField>` | ``UIView/Event/submitted(control:text:)`` on Enter | ``UIView/text(named:)`` |
| `<TextArea>` | Nothing, even while typing | ``UIView/text(named:)`` |
| `<Slider>` | ``UIView/Event/changed(control:value:)`` as it moves, ``UIView/Event/committed(control:value:)`` when it stops | ``UIView/value(named:)`` |
| `<Popup>` | ``UIView/Event/selected(control:index:item:)``, with the row's name | ``UIView/picked(named:)`` |
| `<List>` that's selectable | ``UIView/Event/selected(control:index:item:)``, then ``UIView/Event/submitted(control:text:)`` on a double-click | ``TextList/selectedIndex`` |

Fields and buttons in a form report together instead. See <doc:Asking-With-Forms>.

### Checkboxes

A checkbox checks itself, and setting one reports nothing. So if the game can't do what was asked, put
it back:

```swift
case let .toggled(control: "fullscreen", isOn: isOn):
    if !setFullscreen(isOn) {
        view.setSelected(!isOn, named: "fullscreen")
    }
```

### Pop-up lists

![The difficulty list open under its button. Normal is checked, and Hard is dimmed with the words: Finish a town first.](controls-popup)

A ``PopupRow`` has a name for your code and a title for the player. It can also have a smaller second line, a
figure at its right such as a price, and a style that colors the figure. A row that can't be picked yet
is best left in the list, disabled, with the reason as its second line.

- What's picked is kept by name, even while no row has that name, so you can set it before the rows.
  Setting the same rows every frame costs nothing.
- The button shows a pick at once. If the game may refuse it, call ``UIView/setPicked(_:named:)`` with
  what really holds.
- An open list takes all input, wherever it is, and one is open at a time. A ``WindowManager`` handles
  this. On your own, update only the view whose ``UIView/openPopup`` is set, and draw the list last with
  ``UIView/drawPopup(at:)``. It stays on the screen, or inside ``UIView/popupArea``.

### Sliders

A slider's value stays in its range and on its `step`. For something costly, such as working out a
city's budget again, wait for `committed`: it comes once, when a drag ends or after a key moves it.

### Lists

A plain `<List>` is a log. It opens at its newest item and stays there as more arrive. A `selectable`
one is for choosing, so it opens at the top and stays put. Either way, your ``TextList/items`` are what
the index means.

### Text

- ``UIView/setText(_:named:)`` takes text of any length, and the control's `overflow` wraps or shortens
  it. ``UIView/text(named:)`` still gives you all of it.
- Fields paste, copy, and cut with Command on a Mac and Control elsewhere. The caret stays at the end
  for now, so a paste goes there, and copying takes the whole text.
- A `secure` field shows stars and refuses to copy, but its text is the real text. Keep it out of logs.

### Scroll bars

Lists and text areas scroll by themselves, with a slim bar that shows once something doesn't fit and
takes 10 pixels from the text. To scroll one from code, call `scroll(byLines:)` or `scroll(toFraction:)`
on what ``UIView/list(named:)`` or ``UIView/textArea(named:)`` returns. An appearance can
[replace the bar](<doc:Themes-and-Appearances#Draw-your-own-scroll-bars>) with your own art.

### Hide, disable, and choose

- ``UIView/setHidden(_:named:)`` takes the name of a control, box, stack, grid, or page, and hides
  everything in it.
- ``UIView/setDisabled(_:named:)`` dims a control and stops it reporting. Say why nearby, such as in a
  tooltip or a line of dim text.
- ``UIView/setSelected(_:named:)`` fills a button to show it's the chosen one, checks a checkbox, or
  switches to a tab or pane.

### Pictures

``UIView/setImage(_:named:)`` puts a picture from the game, such as a portrait, in a `<Button>` or
`<Visual>`. It keeps its shape. A button draws its background and border behind it, unless its document
gives it an `image`. The game owns the texture, so pass `nil` before you unload it.
