# Asking With Forms

Send a window's answers together, and let Enter and Escape press its buttons.

## Overview

A `<Form>` ties fields and buttons into one question. Enter in a field, a click on its `submit` button,
or a double-click in one of its lists all send the same event, with every field's text.

![A window titled Join a Game, with an address and a password. Its Back button shows Esc, and Connect shows Enter.](forms)

```xml
<UIScript version="1">
  <Window width="340" height="188"/>

  <Form name="join" submit="connect" default="connect" cancel="back">
    <Text name="addressLabel" x="16" y="14" width="308" height="16"
          style="dim" text="Address"/>
    <TextField name="address" x="16" y="34" width="308" height="28"
               placeholder="play.example.com"/>
    <Text name="passwordLabel" x="16" y="72" width="308" height="16"
          style="dim" text="Password"/>
    <TextField name="password" x="16" y="92" width="308" height="28"
               secure="true"/>

    <Text name="problem" x="16" y="150" width="90" height="16"
          style="warning"/>
    <Button name="back" x="100" y="144" width="96" height="28" text="Back"/>
    <Button name="connect" x="204" y="144" width="120" height="28"
            text="Connect"/>
  </Form>
</UIScript>
```

@Snippet(path: "Forms", slice: "events")

The event takes the place of the field's `submitted` and the button's `pressed`. Other buttons in the
form still report `pressed`.

### Check the answers

An empty form still submits, so check for what you need. Fields keep their text, which lets a player
correct one mistake without typing everything again. Say what's wrong beside the form, and put the
keyboard back with ``UIView/focus(named:)``.

You can also disable the `submit` button until the form is ready. That holds back Enter and
double-clicks too.

A form's event carries only text. Read a checkbox, a pick, or a list's choice by name, as
<doc:Using-Controls> shows.

### Name a default and a cancel button

`default` is the button Enter presses, and `cancel` the one Escape does. Each reports as a click on it
would, so your handler needs nothing new. Hudini fills the default with the accent, and once someone
uses the keyboard, writes the key on each. Leave about 60 pixels past a button's words for that.

- **Never make a button that loses work the default.** Give `Keep` both keys, as the city demo's
  [question](https://github.com/tonytins/Hudini/blob/main/Demo/Sources/hudini-demo/Resources/city/confirm.uix) does.
- Call `SetExitKey(.null)` after `InitWindow`, or raylib quits the game on Escape.
- If your game uses Enter or Escape itself, check ``WindowManager/tookInput`` first, so one key doesn't
  do two things. See <doc:Working-Without-a-Mouse>.
- A window that comes to the front between updates leaves that frame's keys alone, so the Enter that
  opened it doesn't answer it too.
- Without a ``WindowManager``, every view you update takes the keys. Update only the one being answered.

The rest of the rules are in [the format](https://github.com/tonytins/Hudini/blob/main/docs/uiscript/UIX.md#enter-and-escape).

### Send again and again

With `clears="true"`, a form empties itself after it's sent, and the field keeps the keyboard, ready for
the next line. That's what a chat wants. Call ``UIView/clearFocus()`` to take the keyboard away.
