# Project Guidelines

## Project structure

Hudini is a Swift library for game interfaces built with raylib-swift, by Tony Bark. Games describe their windows in
UIScript, an XML format kept in [docs/uiscript/UIX.md](docs/uiscript/UIX.md), and Hudini lays them out, draws them,
and reports what the player did. The games built on it, CityLimits, Simburbia, and Distro Tycoon 2 among them, are
small operating systems in their own right, so what goes in is what an interface like that is expected to have. See [the roadmap](docs/ROADMAP.md) for where it's going.

This file holds the rules every change follows. Read the guide for the work at hand rather than all of the docs.

| Working on | Read |
| --- | --- |
| Finding where something lives | [Project structure](#project-structure) |
| Building or checking a change | [Build and test](#build-and-test) |
| The UIScript format, or a reader of it | [docs/uiscript/README.md](docs/uiscript/README.md), [docs/uiscript/UIX.md](docs/uiscript/UIX.md), [docs/uiscript/UIS.md](docs/uiscript/UIS.md), [docs/UISCRIPT.md](docs/UISCRIPT.md), and [The format](#the-format) |
| A control, a window, or drawing | [Swift and raylib](#swift-and-raylib) and [REVIEW.md](REVIEW.md) |
| The roadmap or documentation status | [docs/ROADMAP.md](docs/ROADMAP.md) and [Keeping docs current](#keeping-docs-current) |

- `Sources/Hudini` holds the library: the UIScript model and its readers (`UIScript*.swift`, and `UISReader.swift` for
  `.uis` files), the views that lay a document out (`UIView.swift`), the windows and their manager, and the controls.
  Its DocC catalogue is `Hudini.docc`: `Hudini.md` is the site's front page, `Articles` the guides, `Tutorials` the
  lemonade stand, with every step's files whole in its `Code`, `Extensions` the
  main types' examples and topic groups, and `Resources` the pictures. `FigtreeData.swift` is the
  built-in font as text; don't open or edit it by hand.
- `Tests/HudiniTests` covers it. Some tests read the demo's documents.
- `Snippets` holds the code the guides show, as small programs `swift build` compiles for Hudini and never for the games
  that depend on it. `Snippets/Documents` holds the `.uix` and `.xml` files they read.
- `Scripts/build-tutorial.sh` builds every step of the tutorial, and `Scripts/docs-pictures.sh` retakes the
  documentation's pictures from the snippets, those steps, and the demo, on Linux.
- `Demo` is a package of its own, which depends on this checkout by path. Keep it out of the root `Package.swift`, so
  games that depend on Hudini never see or build it.

The demo (`Demo/Sources/hudini-demo`) opens on a menu (`Menu.swift`), in Hudini's default look, with six demos:

- **The Sims**-style one, the rest of `main.swift`, with its documents in `Resources` and its look in
  `appearance.xml`. Its control panel is made of scenes, in `Resources/panel`, and its lemonade stand is a `.uis` file that
  the control panel and a window both place.
- **CityLimits**-style, `CityDemo.swift`, with its documents in `Resources/city`, and CityLimits' look in
  its `appearance.xml`: HUD panels outside a `WindowManager`, a tool palette that's a `<Grid>`, windows as small classes
  with their own handlers, a city panel whose tabs switch with no code of the demo's, settings on a page that
  scrolls, with a text size that draws the HUD and windows larger, and two drawers: milestones over a skyline of the demo's,
  and Meet, with tabs. `CityMenu.swift` has its main menu and tabbed credits,
  which are `<Shell>` documents.
- **PearOS**, `PearOS.swift`, with its documents in `Resources/pearos`: a pretend desktop, a `<Shell>` whose bar shows
  its own menus and the front window's, the shape Distro Tycoon 2 gives its menu bar.
- **Opal 3.1**, `Opal.swift`, with its documents in `Resources/opal`: the other choice, a desktop whose windows each
  show their menus in a bar of their own.
- **Lemonade Stand**, `LemonadeStand.swift`, with its documents in `Resources/stand`: the tutorial's finished game with a
  drawer for its pause menu. Its rules, look, and windows are copies, so a change to the tutorial's may belong there too.
- **Departure Board**, `DepartureBoard.swift`, with its documents in `Resources/station`: a railway station's screen, a
  `<Shell>` whose trains are `<Scene>`s repeated for each row the demo gives it. Its rules are in `Timetable.swift`, which
  `DemoTests` covers.

## Build and test

```sh
swift build                                   # the library and Snippets; must build with no new warnings
swift test                                    # its tests
swift build --package-path Demo               # the demo
Scripts/build-tutorial.sh                     # every step of the tutorial
swift test --package-path Demo                # the demo's own content, such as its CST text
swift run --package-path Demo hudini-demo     # open it and look
swift package generate-documentation --target Hudini --warnings-as-errors   # fails on a broken symbol link
```

The demo reads its text with SwiftCST; Hudini itself doesn't depend on it.

Passing tests don't show that a window works. Tests that need no graphics context stay headless; text measurement and
drawing need a raylib window, so check those in the demo, as [Visual checks](#visual-checks) says. Report the checks
that ran and anything that couldn't be checked.

## Swift and raylib

- Follow the `swift-guidelines`, `raylib-swift`, and `swift-docc` skills in `.agents/skills`. Where they disagree with
  this file, this file wins.
- Match the package's Swift 6 language mode and its existing naming and formatting.
- Use the resolved raylib-swift API. raylib's functions are global; don't assume C names, or documentation for another
  version, match the Swift interface.
- Mark types that draw or read input `@MainActor`, as raylib-swift does with raylib's functions. Leave the UIScript,
  `.uis`, and `Appearance` model nonisolated so documents can be read off the main actor, and keep `InterfaceTheme`
  `Sendable` with only its drawing and measuring on the main actor. The tests and the demo use main-actor default
  isolation; the library doesn't, so its isolation shows on each declaration.
- Read input and update state before drawing, and keep drawing free of state changes.
- Give each new public symbol a DocC comment, with `- Parameters:` when it takes more than one, and add new types to a
  group in `Sources/Hudini/Hudini.docc/Hudini.md`. A nested type, or a member of a type with a page in `Extensions`,
  goes in a group there.

## Dependencies

raylib-swift and swift-docc-plugin, and nothing else. Hudini is a library other games pull in, so every dependency is
one they inherit. Anything new needs Tony Bark's approval, goes in a change of its own, and is called out in the
commit message.

## The format

UIScript is a format other games and tools, such as Depot, read and write, so it changes the way
[Forward compatibility](#forward-compatibility) says.

- While the format is a draft, `version` stays at `1`.
- A new optional attribute is one an older reader can ignore and still show something correct. Say in the spec what a
  reader that ignores it shows.
- A new element that has no safe fallback is refused by older readers as unknown. That's the right failure: say so in
  the spec.
- A document that can't be read is reported with what's wrong and where. Never show a guess.

## Golden Rules

### Design process

- **Iterate.** A first design or name is a draft. Rebuild clumsy parts as understanding improves.
- **Ask when a decision is open**, and explain the reasoning behind what you suggest. A request that starts a
  discussion ("discuss", "brainstorm", a question) gets an answer, not code.
- **Serve the games.** The games built on Hudini are small operating systems in their own right, with windows, menus,
  and forms. A feature can go in because an interface like that is expected to have it, before a game asks. What games
  ask for comes first. Finish what goes in: tested, documented, and shown in the demo. Keep what's specific to one
  game in that game, and what any game could use here.
- **Do one thing.** Give each type, control, and function one clear purpose. Split separate jobs instead of growing an
  old one with unrelated options.
- **Keep the game in charge.** Hudini reports what the player did, and the game decides what it means. Content,
  actions, and saved state belong to the game.
- **Keep it simple.** When approaches meet the same need, prefer the one with fewer parts, assumptions, and special
  cases. Keep complexity when a real requirement needs it.
- **Say what you're unsure of**: assumptions, unchecked behaviour, and what needs testing.

### Never crash

A crash in Hudini takes a game down with it.

- A document, image, or font that's missing or wrong is reported, and the window still opens with what it could read,
  or the game is told it can't. A missing image draws a red outline.
- Bounds, sizes, indices, and text lengths from a document or a game are checked before they're used. An empty or
  tiny window, or a list with nothing in it, is normal.
- Bound every loop that depends on a document or on input, and don't allocate per frame where it can be avoided.

### Reduce cognitive complexity

- Write code a reader can follow without holding too much in mind.
- Make the flow easy to follow: avoid deep nesting, hidden control flow, and compressed logic.
- Keep necessary complexity visible rather than hiding it behind indirection or shorter syntax.
- Refactor when the result is easier to understand, not merely shorter, and keep the behaviour.

### Compose from separate parts

When a design gets complicated, look for two jobs being done as one. Pull them apart into small pieces that each decide
one thing, and build the whole by putting them together. `KeyboardOwner` says whose the keyboard is and knows nothing of
windows, and `WindowManager` acts on its answer.

- **Give each decision one owner**, and have everything else ask it. Two places that both decide will disagree.
- **Split where things change for different reasons**: who gets a key, where something sits, and how it looks.
- **Pass plain values between pieces.** If one has to know how the other works, the split is in the wrong place.
- **Keep the rule apart from what carries it out**, so the rule can be tested with no window open.
- **Add a piece before another case.** When a third kind joins a rule written for two, take the rule out first, and the
  new kind becomes one more value handed to it.
- **Reach for a plain value first**, and a protocol, such as `Container`, once several kinds answer the same question.
- **Don't split to be tidy.** Something only ever changed, read, and tested with its neighbor belongs with it, and a layer
  that only passes things along separates nothing.

### Voice

Trust the reader. Lead with the outcome, explain only what matters, and stop. Docs, DocC comments, and error messages
are read by people building games: say what happens and what the reader can see, in plain words.

### Credits

Hudini's UIScript and its demo are inspired by The Sims Online's interfaces. Give a larger work credit once, in the
README or the roadmap, and describe Hudini in its own terms everywhere else. Credit directly
derived code beside it, in a comment.

### Visual Checks

If DistroBox, Docker, or Apple Container are available, run visual checks on a drawing or layout in the demo within a container, on a display number that's free.

```sh
Xvfb :99 -screen 0 1280x800x24 -nolisten tcp &
export DISPLAY=:99
```

If none of these environments are available, stop and say so.

## Keeping docs current

Describe only what works today.

- `docs/uiscript/UIX.md` when the `.uix` format changes, `docs/uiscript/UIS.md` when the `.uis` format or how
  Hudini reads it changes, and the guide that covers it, with a line in the change log of `docs/UISCRIPT.md`, when how
  Hudini reads or shows a document changes.
- `docs/ROADMAP.md`: tick what landed, with what checked it.
- `README.md` when a feature or the setup changes. It keeps the pitch, the installation, and one example, and the rest
  goes in a guide in `Hudini.docc/Articles`, and the DocC catalogue with the public API.
- A tutorial's step shows a whole file from `Tutorials/Code`, so a change to one goes in every later step of that file
  too. Each step has to compile, and `GuideTests` reads the documents.
- A guide's Swift comes from a file in `Snippets`, shown with `@Snippet`, so it can't stop compiling unnoticed.
  DocC can't show a file that isn't Swift, so a guide has a copy of its document in an XML block, and `GuideTests` fails
  when that and the file in `Snippets/Documents` differ. Short pieces that need the game around them can stay in the guide. `GuideTests` reads every XML example,
  and keeps lines to the 76 characters the site shows. A `Sample-` page's code has to be in a file the page links to. Its
  pictures come from `Scripts/docs-pictures.sh`: retake them when what they show changes, and keep them under 2 MB in all.
- This file when the layout or the rules change.

State breaking changes, new dependencies, and anything you couldn't check in the commit message. If you notice a risk
outside your task, report it rather than fixing it quietly.

See [REVIEW.md](REVIEW.md) for the project's review checklist.

## Personal configuration

Keep personal preferences and machine-specific guidance in git-ignored `*.local` files or folders, such as
`AGENTS.local.md` or `stash.local/`, rather than here. Check for relevant local guidance before environment-specific
work.
