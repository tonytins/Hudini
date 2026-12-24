# Hudini Documentation

This directory holds the UIScript format, Hudini's design notes, and its roadmap. How to use Hudini is on
[the documentation site](https://tonytins.github.io/Hudini/documentation/hudini/).

- New here? [Getting Started](https://tonytins.github.io/Hudini/documentation/hudini/getting-started/),
  on the documentation site, goes from an empty package to a working window,
  [a tutorial](https://tonytins.github.io/Hudini/tutorials/hudini/) makes a small game, and the guides cover the rest.
- [UIScript](uiscript/README.md) covers the format's two forms: the original Maxis
  `.uis` files ([UIS.md](uiscript/UIS.md)) and [UIScript Extended](uiscript/UIX.md),
  Hudini's XML `.uix` format whose spec Hudini keeps. The spec texts are in the public
  domain under [CC0](LICENSE).
- [UIScript in Hudini](UISCRIPT.md) has the change log of how Hudini reads the format, and where each part of the old
  guide went.
- The Sims Online's text tables are specified in
  [SwiftCST's CST format](https://github.com/tonytins/swift-cst/blob/main/doc/CST.md), which also reads them.
- [Roadmap](ROADMAP.md) tracks the milestones so far and the questions still open.
- [`design/`](design/) holds dated design notes, written and approved before a larger change
  is built, such as [an appearance windows share](design/2026-11-25-appearance.md).

## Where Hudini came from

Hudini started as part of [CityLimits](https://github.com/tonytins/citylimits),
an open source city simulation based on Micropolis and written in C#. CityLimits
needed its windows, text fields, and dialogs to work the same way across the
game's different modes, so those pieces became reusable components rather than
being rebuilt for each one.

Those components were then ported to Swift for NewSO (NSO), an open source
reimplementation of The Sims Online that was itself ported from CityLimits' C#
code, where they lived in [SimsCraft](https://github.com/tonytins/SimsCraft) as a
package named NSOInterface. The port kept the original window frames, text
controls, panels, and button rows, and it is why the default colors match NSO's.

It became clear the library was useful beyond one game, so it was split out as
Hudini for use across raylib projects. Separating it also gave it room to grow in
a new direction: UIScript, an interface description inspired by the `.uis` files
The Sims Online shipped with. Hudini now reads those files as well as its own
friendlier [XML format](uiscript/UIX.md).

## Design influences

Hudini takes inspiration from Apple's Human Interface Guidelines and GNOME's
Human Interface Guidelines, while developing its own approach for game
interfaces built with raylib. These references are starting points, not rules
Hudini needs to reproduce.
