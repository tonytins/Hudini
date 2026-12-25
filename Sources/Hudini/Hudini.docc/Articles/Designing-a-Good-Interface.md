# Designing a Good Interface

Six rules that make a window easy to read, and how Hudini helps with each.

@Metadata {
    @PageImage(purpose: card, source: "good-interface", alt: "The same budget window before and after.")
}

## Overview

These two windows say the same thing. The one on the right says it first.

![Two budget windows. On the left, every line and button looks alike. On the right, Losing $120 a month leads in red, the figures sit on a page, and Done is filled.](good-interface)

Hudini's own look follows these rules, so you get some of them before you do anything. This is the
document on the right:

```xml
<UIScript version="1">
  <Window width="290" height="196"/>

  <Text name="net" x="16" y="14" width="258" height="20" style="lead"
        text="Losing $120 a month"/>
  <Text name="note" x="16" y="38" width="258" height="16" style="dim"
        text="Roads cost more than taxes bring in"/>
  <Style name="lead" textColor="warning" font="title" fontSize="title"/>

  <Box name="figures" x="12" y="64" width="266" height="66"/>
  <Text name="taxLabel" x="24" y="74" width="80" height="16" style="dim"
        text="Taxes"/>
  <Text name="tax" x="192" y="74" width="74" height="16" style="value"
        text="$840" alignment="right"/>
  <Text name="roadsLabel" x="24" y="102" width="80" height="16" style="dim"
        text="Roads"/>
  <Text name="roads" x="192" y="102" width="74" height="16" style="value"
        text="$960" alignment="right"/>

  <Form name="budget" default="done">
    <Button name="reset" x="12" y="152" width="74" height="28"
            text="Reset"/>
    <Button name="help" x="94" y="152" width="74" height="28" text="Help"/>
    <Button name="done" x="178" y="152" width="100" height="28"
            text="Done"/>
  </Form>
</UIScript>
```

### 1. One thing leads

Decide what someone opens the window to learn, or to do, and make that the biggest thing in it. Here it's
whether the city is losing money, so that takes the top line in the title typeface. Everything else
steps back.

The ready-made styles do most of this: `heading` or `value` for what leads, `dim` for labels and notes. For
buttons, give the window's form a `default`, or one button the style `primary`. With two
filled buttons, neither leads.

### 2. Surfaces come in steps

The frame is one shade, the page on it another, and a field in the page a third. The eye reads the steps
as groups, with no lines needed between them. Put a `<Box>` behind figures that belong together.

### 3. What's chosen is filled

A chosen tab, tool, or row should be plain at a glance, so a different color of text isn't enough. Call
``UIView/setSelected(_:named:)`` and Hudini fills it with the accent.

### 4. Color means something

Keep the accent for what's chosen and for the way on. Green is good news, and red is bad, as in the
`good` and `warning` styles. When everything is colorful, nothing stands out.

Say it in words too. "Losing $120 a month" works for someone who can't tell red from green, where a red
"$120" doesn't.

### 5. The front window is obvious

With several windows open, a player has to know which one their keys go to. A ``WindowManager`` gives the
front one a full title bar and a deeper shadow, and fades the rest.

### 6. Keys sit by what they do

Nobody reads a list of shortcuts. Name a form's `default` and `cancel` buttons, and Hudini writes Enter and
Esc on them once someone uses the keyboard. Menus show their own shortcuts.

### Break them on purpose

These are where to start, not a law. A game set in a 1995 office may want gray buttons that all look
alike. Just make sure the player can still tell what matters.

### Look at it as a player would

- Read the window from across the room. What do you see first?
- Take away the color. Can you still tell good news from bad?
- Put in the longest name and the biggest number the game allows, then nothing at all.
- Open it at 200%, and use it without the mouse. See <doc:Making-Text-Larger> and
  <doc:Working-Without-a-Mouse>.
