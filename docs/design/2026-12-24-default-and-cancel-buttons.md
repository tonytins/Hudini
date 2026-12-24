# Default and cancel buttons

**Status:** approved 2026-12-24. Built. **Date:** 2026-12-24.

A form names the button Enter presses and the one Escape presses, so a question can be answered without the mouse.

```xml
<Form name="answer" default="no" cancel="no">
  <Button name="no" x="96" y="74" width="90" height="26" style="primary" text="No"/>
  <Button name="yes" x="196" y="74" width="90" height="26" style="button" text="Yes"/>
</Form>
```

The rules are in [UIScript Extended](../uiscript/UIX.md#enter-and-escape). This note keeps the reasons.

## Approaches

- **On `<Window>`.** One pair for the whole window. Simple, but a settings window can have several groups of controls,
  each with its own button, and one pair can't say which is meant.
- **On `<Button>`**, as `key="enter"`. Nothing stops two buttons claiming a key, and it invites every other key.
- **On `<Form>`** (picked). A form already groups controls with their button, and a window can have as many as it needs.

## Decisions

- **Separate from `submit`.** Reusing it would make Enter submit every form written so far, such as a chat that's always
  open.
- **The form in use gets the key**, and otherwise the only one shown that names a button for it. With several and none in
  use, nothing happens: guessing could press the wrong one.
- **A key press is a click.** It reports the same events, so a game's handler needs nothing new.
- **Refused in a `<Panel>`.** A panel is always on screen, and would keep Enter and Escape from the game.
- **A window ignores the keys on the frame it comes to the front**, so the Enter that opened it doesn't answer it.
- **A disabled button uses the key up; a hidden one doesn't.** A greyed-out Save shows why nothing happened. A button on
  another tab shows nothing, so the key stays the game's.
- **The outline is only for buttons with no style or image.** A document that styles its buttons has already said which
  one stands out.

## Left out

[Moving between controls with Tab](2026-12-24-tab-between-controls.md) came next. Other keys for buttons wait until something needs them.
