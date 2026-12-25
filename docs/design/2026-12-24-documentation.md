# Documentation to learn from

**Status:** approved 2026-12-24. In progress. **Date:** 2026-12-24.

Every public type has a comment, but the site is a list of types. Someone new has to start from the README, a long guide
to UIScript, and the demo's source. This makes the site the place to learn Hudini: an introduction, a tutorial, guides,
sample code, and a reference that's easy to search.

## Approaches

- **Keep the guides in `docs` and link to them.** Nothing moves, but the guides can't link to types, and their code can
  stop compiling unnoticed.
- **Copy the guides to the site.** Both places read well, until one is updated and the other isn't.
- **Move the guides to the site** (picked). One copy, linked to the types and compiled. The README keeps the pitch, the
  installation, and one example. `UISCRIPT.md` keeps its change log and points to the guides, so old links still land.

The format's specs stay in `docs/uiscript`, since other programs read the format too.

## What it will have

- **An introduction:** what Hudini is, what it can look like, and where to go first.
- **A tutorial, Build a lemonade stand:** one small game from an empty package, in four parts. Show a window, make it work
  with buttons and a price slider, add a second window and a question, and give it a look of its own.
- **Guides:**
  - Start: Getting Started, how a frame works, which parts to use.
  - Documents: controls, forms, laying things out, panels.
  - Windows: managing windows, menus and status items.
  - Look: designing a good interface, themes and appearances, fonts.
  - For everyone: the keyboard, larger text.
  - Going further: drawing your own parts, reading `.uis` files, testing with snapshots, when something goes wrong.
- **Sample code:** a page for each demo and the finished lemonade stand, with what it teaches and which file to open.
- **A reference** with every type in a group, and examples on the main ones.

## Decisions

- **Guide code comes from `Snippets`.** `swift build` compiles it, so a change that breaks a guide fails the check. Games
  that depend on Hudini don't build it. A guide's documents are files in `Snippets/Documents`, and a test keeps the guide's
  copy the same, since DocC can only show Swift from there. Getting Started keeps its document in its Swift, so it's one
  file to paste.
- **DocC doesn't compile a tutorial's code**, so `Scripts/build-tutorial.sh` builds each step.
- **Pictures are taken by a script from running code**, on Linux, so they can be retaken when the look changes.
- **Pictures stay under 2 MB in all.** Every game that depends on Hudini downloads them. They're PNG, which keeps text
  sharp, until the total calls for turning the largest into JPG.
- **Only the types with many members have a page of topic groups.** DocC's own grouping, by kind, is enough for the rest.

## Phases

- [x] Phase 1: Scaffolding. The introduction, topic groups, snippets, the picture script, and Getting Started.
- [x] Phase 2: Guides. The rest of the articles, with the README and `UISCRIPT.md` trimmed.
- [x] Phase 3: Tutorial. The lemonade stand, and the check that builds it.
- [x] Phase 4: Samples and reference. The demos' pages, and examples on the main types.
