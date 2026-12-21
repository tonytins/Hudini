# UIScript

UIScript describes a game interface: its window, resources, styles, and controls. It has two forms:

- **[UIS.md](UIS.md)** describes the original UIScript format, Maxis' plain-text `.uis` files for The Sims Online,
  and how Hudini reads them.
- **[UIX.md](UIX.md)** specifies UIScript Extended, Hudini's XML form (`.uix`) that takes the same ideas further.
  Hudini keeps this spec and reads all of it but submenus.

Hudini reads both forms into one model. [UIScript in Hudini](../UISCRIPT.md) says how a Swift host uses them.

Both spec texts are in the public domain under [CC0](../LICENSE), so anyone may implement them.
