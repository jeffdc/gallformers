---
name: Gallformers
description: The Gallformers design system's rules, foundations and words on screen; values live in assets/css/system/tokens.css and the component catalog in docs/design-system/components.md.
---

# Design System: Gallformers

## Overview

The design system is how Gallformers looks and behaves: one set of tokens (color, type, space), one set of components built from them, and a few page patterns built from those. Every page, public and admin, is built from it. Anyone writing UI, person or agent, starts here.

Gallformers keeps its own character: the maroon, the sky-blue header, the autumn orange and League Spartan. The system decides how much room things take and makes them behave the same way everywhere.

- **Information first.** Curators and naturalists come to read and compare. Spend space on content, not chrome: no bands around headings, no cards around regions, no sticky chrome beyond what navigation needs.
- **One way to do each thing.** One page header, one table, one section, one dialog, one save model. Variants are explicit attributes, not copies.
- **Two densities, one system.** Reading for the public site, Working for admin. Same tokens, same components, different sizes.
- **Structure and color carry meaning.** Every border, fill, chip and color says something true about the content.

The system lives in three documents and one page:

- This file: the rules, the foundations (color, type, space, layout, depth, icons, motion, dark mode), words on screen, accessibility, and how the system changes.
- [components.md](../docs/design-system/components.md): which component to use for each need, and when not to.
- [patterns.md](../docs/design-system/patterns.md): the page templates and the interaction patterns (saving, empty states, loading, confirmation, errors, bulk actions, keyboard).
- The style guide at `/dev/design-system` (development only; `dev/gallformers_web/dev/design_system_live.ex`) renders every token and component in light and dark, with its code.

### The five rules

1. **Use a component before writing markup.** Look in [components.md](../docs/design-system/components.md). If a component almost fits, extend it. If none fits, propose one (see Changing the system); don't hand-roll a card, table, header or button.
2. **Style with tokens, never raw values.** Colors are semantic (`text-ink`, `bg-surface`, `border-line`, `text-ok`), sizes are semantic (`text-section`, `text-meta`), and radius, shadow and widths come from tokens. No Tailwind palette colors (`text-gray-500`), no default type scale (`text-sm`), no hex values, no `dark:` variants, no arbitrary values (`top-[78px]`).
3. **Density comes from context, not from each element.** Public pages read at the Reading density; the admin shell sets the Working density. Components size themselves from it. Don't shrink one table by hand.
4. **Structure means something.** A card is a separate object, not a page region; a section is a heading on a rule. Color marks state or action, never decoration. A chip has a fixed meaning.
5. **Write in the curator's words.** Name things the way gallformers' users and the literature do. See Content.

## Colors

Colors are semantic tokens, each with a light and a dark value; the values are in `assets/css/system/tokens.css`. Templates use the Tailwind utilities generated from them (`text-ink`, `bg-surface-2`, `border-line-strong`); CSS uses the variables (`var(--gf-ink)`).

### Brand

- **Maroon** (`--gf-maroon`, `text-brand`): the wordmark, active navigation, brand text, the home page's display headline and the cynipid mark. Not other page titles, not links.
- **Maroon fill** (`--gf-maroon-fill`, `bg-brand-fill`; hover `--gf-maroon-hover`, `bg-brand-hover`): the fill of the one primary action in a region.
- **Sky** (`--gf-sky`, `bg-sky`): the site header band, the home page's identify band, and selected rows.
- **Sky soft** (`--gf-sky-soft`, `bg-sky-soft`): info surfaces (ID Notes, notices) and row hover.
- **Autumn** (`--gf-autumn`, `bg-autumn`, `border-autumn`): "needs you": marks, dots, stripes, the fills of counts.
- **Autumn ink** (`--gf-autumn-ink`, `text-autumn-ink`): "needs you" as text (counts such as Review 358).

### Neutral

- **Ink** (`--gf-ink`, `text-ink`): primary text and page titles.
- **Ink 2** (`--gf-ink-2`, `text-ink-2`): secondary text: excerpts, descriptions, values in a rail.
- **Muted** (`--gf-muted`, `text-muted`): labels, captions, counts beside headings, placeholders, "Not recorded".
- **Link** (`--gf-link`, `text-link`; hover `--gf-link-hover`): links, an ink blue tuned to the palette.
- **On fill** (`--gf-on-fill`, `text-on-fill`): text on a filled surface (a primary button).
- **Overlay** (`--gf-overlay`, `bg-overlay`): the backdrop behind a dialog.
- **Paper** (`--gf-paper`, `bg-paper`): the page ground.
- **Surface** (`--gf-surface`, `bg-surface`): panels, inputs, tables, dialogs.
- **Surface 2** (`--gf-surface-2`, `bg-surface-2`): wells, table heads, the admin sidebar.
- **Line** (`--gf-line`, `border-line`): hairlines between rows and around panels.
- **Line strong** (`--gf-line-strong`, `border-line-strong`): control borders and the rule under a section heading.

### State

State colors mark state and nothing else. Each has a text color and a background meant to be used together.

- **OK** (`text-ok bg-ok-bg`): complete, approved, saved.
- **Warn** (`text-warn bg-warn-bg`): in progress, holds approval, needs a look.
- **Danger** (`text-danger bg-danger-bg`): errors, destructive actions, conflicts.
- **Info** (`text-info bg-info-bg`): neutral notices.

The range map's fills (`--gf-map-*`; utilities `bg-map-documented`, `bg-map-country`, `bg-map-excluded`, `bg-map-none`) belong to the map's legend and are used only by the map.

### Named Rules

**The One Primary Rule.** One primary action (maroon fill) per screen region. Everything else is a secondary or ghost button.

**The Link Color Rule.** Links are ink blue everywhere, including in Markdown. Navigation links take their color from the navigation component.

**The Word With The Color Rule.** Color never carries meaning alone: a state chip has a word in it.

**The Contrast Rule.** Every text pairing meets WCAG AA (4.5:1) in both themes. Muted text goes only on paper, surface and surface-2. Autumn is under 4.5:1 on paper: use it for marks and fills, and autumn ink for text.

### Dark mode

Every color is a token with a dark value, and the whole site, public and admin, follows the viewer's theme.

- **How it switches.** With no theme chosen, the page follows the OS setting (`prefers-color-scheme`; `<html>` has no `data-theme`). The theme switch in the header and the admin top bar (`theme_switch`: Match my device, Light, Dark) saves a choice as `gf-theme` in the browser and sets `data-theme` on `<html>`; the root layout's `#theme-init` script applies a saved choice before the page paints. `assets/js/theme.js` holds the logic.
- **Regions.** `data-theme="dark"` or `data-theme="light"` on any element sets that region's theme (the style guide previews components both ways).
- **Light-only and dark-only content.** `gf-only-light` and `gf-only-dark` show an element in one theme only (the header's color and white wordmarks).
- Never use `dark:` variants. If a color is right in light and wrong in dark, the fix is a token.
- The range map keeps its light basemap and fills in both themes.

## Typography

### Typefaces

- **League Spartan** (`font-brand`): brand, navigation, page and section headings. Not for running text, data or scientific names: it has no true italic and sets wide.
- **Source Sans 3** (`font-sans`, the default): all text, tables, forms and labels. True italics for scientific names; tabular figures for counts and years.
- **Source Serif 4** (`font-serif`): only for what a Source wrote: quotes and excerpts, "The Source wrote" in review. It separates the literature from Gallformers' own words.

All three are self-hosted under the SIL Open Font License; nothing loads from a font service. Scientific names are always italic; inside a League Spartan heading, italics switch to Source Sans (`base.css`), so a name in a heading gets true italics.

### Hierarchy

Sizes are semantic and change with the density context (the values for Reading and Working are in `tokens.css`). Use the utility named for the role, never a raw size.

- `text-display`: the home page's one headline, in League Spartan and the brand color. Reading only.
- `text-page`: the page title (h1).
- `text-section`: a section heading (h2).
- `text-subsection`: a heading inside a section (h3).
- `text-lead`: an intro paragraph.
- `text-body`: running text.
- `text-ui`: table cells, list rows, controls.
- `text-meta`: secondary lines, counts, metadata.
- `text-caption`: captions, credits.

Weights: 400 for text, 600 for labels and emphasis, 650 for headings. Headings use `text-wrap: balance`. Running text stays within `max-w-text` (about 70 characters). The base stylesheet sizes `h1`–`h3` from this scale, so a bare `<h2>` is already a section heading; a class on a heading overrides it.

### Named Rules

**The Sentence Case Rule.** Everything is in sentence case. No all-caps and no tracked-out letter-spacing, on labels, table heads and chips alike; the conformance check flags `uppercase` and `tracking-wide`.

**The Two Labels Rule.** Two label styles cover what small caps used to. A label beside or above its value (a label/value pair, a meta line) is `text-meta text-muted`, as in `fact_list`. A group heading over a run of items (a table's column heads, a menu's or result list's groups, a Facts category) is `text-meta font-semibold text-muted`.

**The No Eyebrow Rule.** No small label above a heading: the heading carries its own weight. What an eyebrow would say goes in the meta line under the heading, or nowhere.

## Layout

### Spacing and density

The density context sets sizes for everything inside it. Public pages use Reading (the default). The admin shell adds `gf-density-working`, which switches to Working. `gf-density-reading` switches back to Reading inside the admin shell, for admin pages that are reading work rather than scanning lists (a Source's one-at-a-time review).

| Token | Utility | Use for |
|---|---|---|
| `--gf-row-h` | `h-row`, `min-h-row` | Table and list rows |
| `--gf-ctl-h` | `h-ctl` | Inputs, selects, buttons |
| `--gf-gap-section` | `gap-section`, `mt-section` | Between sections |
| `--gf-gap-block` | `gap-block` | Between blocks inside a section |
| `--gf-pad-panel` | `p-panel` | Inside a panel |
| `--gf-page-x` | `px-page-x` | Page side gutter on wide screens |

Inside a component, use Tailwind's 4px spacing scale (`gap-2`, `px-3`) for small internal gaps. Between page parts, use the semantic tokens, so density applies. Lay out siblings with flex or grid and `gap`, not margins on each element.

### Widths

| Utility | Use for |
|---|---|
| `max-w-page` | Public page content, fluid below 1920px |
| `max-w-text` | Running text, articles |
| `max-w-lead` | A page header's description, so a one-sentence description stays on one line |
| `max-w-form` | A single-column admin form |

- **Public pages** fill the screen up to `max-w-page` with `px-page-x` gutters (16px on phones). A wide screen shows more, never wider margins: photo grids add columns (`gf-photo-grid`), card grids add a column at `2xl`. Detail pages use a main column and a 420px rail; the rail stacks under the title on phones, with the photo first.
- **Admin pages** fill the space beside a 212px sidebar. Edit pages use a main column and a 300px rail for facts about the record.
- **The Fact inspector's sheet** (`gf-sheet`): on a phone a bottom sheet at most `--gf-sheet-max-h` tall; in the rail on wide screens, sticky under the header and at most `--gf-sheet-rail-max-h` tall. Both scroll inside.
- **Sticky chrome budget: 100px.** The public header is 64px, with a 48px logo and Identify as its one filled button. The admin top bar is 44px, plus the step bar on review pages. The footer is never fixed.
- Long lists of short names (families, Hosts, a Source's Galls) flow into columns instead of one narrow column.
- At phone width (about 400px) every row wraps or stacks; only tables, maps and code scroll sideways, each in its own container.

## Elevation & Depth

| Token | Utility | Use for |
|---|---|---|
| `--radius-ctl` | `rounded-ctl` | Controls, chips' square corners, kbd |
| `--radius-panel` | `rounded-panel` | Panels, images, dialogs, tables |
| — | `rounded-full` | Chips, avatars, dots |

Nothing else rounds. Elevation is flat: panels have a 1px `border-line`, not a shadow. Only things that float above the page (menus, popovers, dialogs, toasts, the phone's bottom sheet) use `shadow-float`.

## Components

The catalog is [components.md](../docs/design-system/components.md): an index of every component by group, each group's file holding one entry per component, saying its job, when to use it and when not. Components are HEEx function components in `lib/gallformers_web/components/`; most are imported into every template through `GallformersWeb.html_helpers`, and `FactsComponents`, `ReviewComponents`, `KeyComponents` and `RankPageComponents` by the pages that use them. Each component's attributes and slots are in its `attr`/`slot` declarations and `@doc`. Sizes come from the density context and colors from tokens: a caller passes `class` for layout only (margins, grid placement), never to recolor or resize a component.

### Icons

Phosphor icons (`ph-*`, MIT) for interface actions and Gallformers' own domain icons (`gf-*`: gall, host, taxon, source, place) through `icon`. Icons sit at 1em beside text and inherit its color. An icon-only button has an accessible label. Icons never replace a word where the word is clearer.

The cynipid mark (`cynipid_mark`) is not an icon: it is Gallformers' own drawing, used as decoration, once on a page at most.

### Motion

Motion explains a change: a row expanding, a dialog opening, an item leaving after a decision. Keep it under 200ms, ease-out, and never animate content into view on load. `prefers-reduced-motion` turns it off (`base.css`).

### Where things live

| What | Where |
|---|---|
| Tokens (raw values, light and dark, densities, Tailwind mapping) | `assets/css/system/tokens.css` |
| Typefaces | `assets/css/system/fonts.css`; files in `priv/static/fonts/` and, for League Spartan, `priv/static/branding/Font/` |
| Element defaults (`@layer base`) | `assets/css/system/base.css` |
| Component styles (`@layer components`) | `assets/css/system/components.css` |
| Components | `lib/gallformers_web/components/` |
| Conformance check | `GallformersWeb.DesignSystem.Conformance` (`test/support/design_system/conformance.ex`, a heartwood_guardrails `Patterns` ratchet), its test `test/gallformers_web/design_system/conformance_test.exs`, and the baseline `test/support/design_system_baseline.json` |

**The Cascade Layer Rule.** Every stylesheet rule lives in a cascade layer (`base` or `components`), so a utility class on an element always wins over it. Keep it that way: an unlayered rule silently overrides every template.

## Do's and Don'ts

### Do:

- **Do** take a component from the catalog, and extend it when it almost fits.
- **Do** style with semantic tokens and let the density context size things.
- **Do** use a `section` (a heading on a rule) for a page region and a `panel` only for one separate object.
- **Do** give every state color a word, and keep chips to their fixed meanings.
- **Do** set what a Source wrote in Source Serif, and Gallformers' own words in Source Sans.
- **Do** keep one primary action per region and one `h1` per page, in the `page_header`.

### Don't:

- **Don't** hand-roll a card, table, header, button or dialog.
- **Don't** use Tailwind palette colors, the default type scale, hex values, `dark:` variants or arbitrary values.
- **Don't** wrap a section in a panel, or put a region in a card.
- **Don't** use color for decoration, or color without a word.
- **Don't** use all-caps, tracked-out labels or eyebrows.
- **Don't** raise the conformance baseline.

## Content

Words are part of the interface. Gallformers' readers are naturalists and curators who know galls, hosts and the literature; write for them.

### Voice

- **Plain and specific.** Say what a thing is or does, in the words a knowledgeable person would use aloud. "Leaving this open holds approval of the Source's Gall statements", not "Pending items block downstream processing".
- **The reader's words, not the system's.** Name things the way the literature and the catalog do: "the gall of *Andricus morrisoni*", "Quercus imbricaria Michx.". Never show internal refs (`t24`, `g1`), batch IDs, file names or method codes in the main view; keep them behind a "Details" disclosure for debugging.
- **Active voice; short sentences.** "Accepting adds 'imbrecaria' as a synonym."
- **No filler.** No "Welcome to", "Please note", "Simply"; no exclamation marks; no apologies in errors.

### Domain terms

**Gallformer** is the noun for the organism that induces a gall, as well as the site's name: "Gallformers on *Quercus*", "Gallformer genera". Never "gall-former" or "gall former". (The domain model's term for the role is Inducer; on screen, readers see Gallformer.)

Gallformers capitalizes its domain concepts, as the domain model does: **Gall**, **Host**, **Inducer**, **Source**, **Fact**, **Trait**, **Observation**. Lowercase when the word is used generally ("a gall on an oak leaf"), capitalized when it means the thing in Gallformers ("this Gall's Hosts"). Ranks are lowercase (family, genus, section). Generations are written as the catalog writes them: (agamic), (sexgen).

Scientific names are italic at genus rank and below, with authors, rank words and generation upright: *Quercus imbricaria* Michx.; *Callirhytis quercuscornigera* (agamic). Use `taxon_name`; don't italicize by hand.

### Labels

- **Buttons say what happens:** "Approve 9 notes", "Add synonym", "Rename", "Delete taxon". Not "Submit", "OK", "Yes".
- **Headings are nouns:** "Hosts", "Sources", "Possible range". Counts go beside them, muted, not in parentheses.
- **Field labels are short nouns;** the help text under the field explains consequences ("The old name is kept as a synonym.").
- **Links say where they go:** "View public page ↗", "Source page". An arrow ↗ marks a link that opens a new tab or another site.
- **Empty values:** say "Not recorded" for a Trait no Source states; "None" only where none is a real answer; never a dash alone in a table cell.

### Numbers and dates

- Thousands separators in counts: 3,976 Galls. Tabular figures in tables and stats (a `data_table` column marked `numeric`, and `stat`).
- Dates: `Oct 28, 2026`. Date and time, in admin only: `Oct 28, 2026 1:43 AM UTC`. Years alone for publications: 1959.
- Ranges with an en dash: 18–32 mm, 1862–1865.
- Units with a space: 3 mm, 1–3 cm.

### Messages

- **Errors** say what went wrong and how to fix it: "That name is already a synonym of *Quercus rubra*. Search for it instead."
- **Confirmations** name the thing and the consequence: "Delete the taxon Acanthaceae? Its 3 synonyms are deleted with it."
- **Success** is brief and past tense: "Saved", "Approved 9 notes".
- **Caveats** sit next to what they qualify, in one line: "Where the Hosts grow, not where the Gall was found."

## Accessibility

WCAG 2.2 AA, public and admin, in light and dark.

- Every page has exactly one `h1`: the page header's title. Section headings are `h2`, nested headings `h3`.
- Text pairings meet AA (The Contrast Rule).
- Focus is always visible: a 2px `--gf-focus` outline, offset 2px (`base.css`). Don't remove it.
- Interactive things look interactive: links are ink blue; buttons have a border or fill.
- Controls have labels; icon-only buttons have an `aria-label`; images have alt text, or `alt=""` when decorative.
- Targets are at least as tall as a control in their density (`h-ctl`).

## Changing the system

### Adding to the system

1. Check the catalog and the style guide. Most needs are a variant of something that exists.
2. If something new is needed (a component, a pattern or a token), propose it to the maintainer with its catalog entry: its job, when to use it and when not. Build it once it is agreed.
3. Build it with a component test and a style guide entry, from tokens only, and add its entry to its group's file and its name to the index in [components.md](../docs/design-system/components.md).
4. A new token goes in `tokens.css` with light and dark values, and a line in this file.

### Replacing a component

Nothing is replaced on its look alone. Before a component replaces another, or a page moves onto the system:

1. Read the old component's entry (its group's file, found through [components.md](../docs/design-system/components.md)) and its code: every call site, and the events, URL parameters, hooks and tests each relies on.
2. The replacement keeps every behavior it finds there. Typeaheads in particular keep their exact mechanics: their look may change, their behavior may not. A behavior change, even a fix, is the maintainer's call.
3. Prefer changing markup around unchanged logic: a page's events, URL parameters and handlers stay as they are, and only its template moves onto the components.

### Mockups

A mockup is made of the system it proposes, so what is agreed can be built as drawn. It is a LiveView under `dev/gallformers_web/dev/mockups/` (compiled in development only), routed in the router's dev-only `:dev_mockups` live session as `/dev/mockups/<page>`. It uses the real components with real data, read through the existing read models; to try a new template over a page's real behavior, copy the LiveView, keep its `mount` and events, and change only `render`. It opens with a "Mockup" notice saying what is real and what isn't, and shows the awkward cases (the longest name, the Gall with 14 Hosts, the empty state) at desktop and phone widths. A component it proposes is plain markup in the mockup file, marked `<!-- PROPOSED: name -->`, and imported nowhere else. Mockups sit outside the conformance check's reach, but still use tokens only, since the built page copies the markup. Delete a mockup once its question is settled.

### The conformance ratchet

`test/gallformers_web/design_system/conformance_test.exs` scans templates and stylesheets for off-system styling and compares each file with its baseline. It fails when:

- a file has more off-system styling than its baseline, or a new file has any. The failure lists each line and the system's replacement. Fix the code; don't raise the baseline.
- a file has less than its baseline. Lock the improvement in with `mix heartwood.baseline GallformersWeb.DesignSystem.Conformance`.

The baseline only goes down.
