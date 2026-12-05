# Project Guidelines

## Project structure

Hudini is a Swift library for game interfaces built with raylib-swift. Reusable
components belong in `Sources/Hudini`, and `Tests/HudiniTests` covers their
behavior. The demo that shows how to use them is a package of its own in `Demo`,
which depends on this checkout by path. Keep it out of the root `Package.swift`, so
games that depend on Hudini never see or build it.

The demo (`Demo/Sources/hudini-demo`) opens on a menu (`Menu.swift`) with four
demos. The Sims Online-style one is the rest of `main.swift`, with its documents in
`Resources`. The CityLimits-style one is `CityDemo.swift`, with its documents in
`Resources/city`. It's the reference for how a Swift port of CityLimits could use
Hudini: HUD panels outside a `WindowManager`, a tool palette that's a `<Grid>`,
windows as small classes with their own handlers, and a city panel whose tabs switch
with no code of the demo's. PearOS is `PearOS.swift`, with its documents in
`Resources/pearos`: a pretend desktop whose `MenuBar` shows its own menus and the
front window's, the shape a game like Distro Tycoon 2 gives its menu bar. Opal 3.1
is `Opal.swift`, with its documents in `Resources/opal`: the other choice, a desktop
whose windows each show their menus in a bar of their own.

## Build and test

- Build with `swift build`.
- Run the test suite with `swift test`. Some tests read the demo's documents from
  `Demo/Sources/hudini-demo/Resources`.
- Build the demo with `swift build --package-path Demo`, and run it with
  `swift run --package-path Demo hudini-demo`. `swift test --package-path Demo`
  checks the demo's own content, such as its CST text, which it reads with
  SwiftCST; Hudini itself doesn't depend on SwiftCST.
- Check the documentation with
  `swift package generate-documentation --target Hudini --warnings-as-errors`,
  which fails on a broken symbol link. Give each new public symbol a DocC comment,
  with `- Parameters:` when it takes more than one, and add new types to a group
  in `Sources/Hudini/Hudini.docc/Hudini.md`.
- Keep tests that do not need a graphics context headless. Text measurement and
  drawing that depend on an initialized raylib window need a separate runtime
  check.

## Swift and raylib

- Match the package's Swift 6 language mode and existing naming and formatting.
- Keep public APIs clear at the call site and document public behavior where
  names alone are not sufficient.
- Use the resolved raylib-swift API and existing component patterns. raylib
  functions are generally global; do not assume C names or documentation for a
  different resolved version match the Swift interface.
- Keep interface state updates separate from drawing where practical, and
  preserve existing behavior when changing public components.
- Mark types that draw or read input `@MainActor`, as raylib-swift does with
  raylib's functions. Leave the UIScript, `.uis`, and `Appearance` model
  nonisolated so documents can be read off the main actor, and keep
  `InterfaceTheme` `Sendable` with only its drawing and measuring methods on the
  main actor. The test targets and the demo use main-actor default isolation;
  the library doesn't, so its isolation shows on each declaration.
- Add or update focused tests and the demo when a behavior change affects how
  callers use a component.

See [REVIEW.md](REVIEW.md) for the project's review checklist.

## Personal Configuration

Keep personal preferences and machine-specific guidance in git-ignored
`*.local` (such as ``AGENTS.local.md``) files or directories, rather than in shared project instructions.
Check for relevant local guidance before environment-specific work. You can
create or update these files for details such as:

- Coding preferences
- Local build and development environment
- Personal shortcuts or workflows
