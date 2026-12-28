# Patterns

How components combine into pages, and how common interactions behave. Every page is one of these templates; a page that fits none is a sign to talk before building. The components are in [components.md](components.md), the rules in [DESIGN.md](../../DESIGN.md).

## Page templates

### Detail page

One thing in depth: a Gall, a Host, a species, a Source, a place.

```
site_shell
  page_header      crumbs (lineage) · title · chips · meta line · actions
  main column                         rail (420px)
    section …                           photo_viewer
    section …                           range_map (card)
                                        also known as · see_also · created/updated
  footer
```

- The first screen shows the name, what identifies the thing (photo, Traits, Hosts) and the start of the evidence (Sources).
- On phones: header, photo, then the main column, then the rest of the rail.
- Empty fields don't take space: missing Traits collapse into one "Not recorded" line; a section with nothing to show is left out unless its absence matters to the reader.
- In Edit mode (`?edit`) the page keeps its shape: each group gains an Add, a Fact-backed value opens its `fact_inspector` with the actions, and editorial fields sit in a panel of label/value rows. Where a page deletes or merges its record, that lives in a `:danger` panel at the foot of the rail.

### Identification

The ID tool: many Galls to narrow down from a Host.

```
site_shell
  page_header       title
  pickers panel     Host species · or Host genus/section · region — always visible
  filter row        filter_select × 5, More filters (one Filters button on phones)
  toolbar           count · active filter chips · Clear all · name filter
  gf-photo-grid     gall_card ≥ 280px
```

- Changing the Host is the most frequent action: the picker is never behind a click.
- Photos are the most important thing on the page. They stay at least 280px; a wider screen adds columns.

### Rank pages

A genus, family, section or other rank of Gallformers.

```
site_shell
  page_header       crumbs (lineage) · title · rank chip · actions
  stats             Galls · Host genera · Undescribed · With photos
  facets (left)     facet_group (only when there are 8+ Galls)
  section Galls     Photos | Table switch
                    gf-photo-grid (sm) of gall_card, each leading with "N hosts"
                    — or — data_table: Gall · Common name · Hosts (sortable) · Plant part · Season
```

- The count of Hosts per Gall (or Galls per Host) is one of the page's most useful facts, especially at higher ranks. Every view shows it; the table sorts by it.
- Above genus, the Galls and the taxa within the rank are tabs (Galls · Genera, or "Within it" when ranks are mixed), one at a time, in the URL through `tab_nav`. The children tab is a dense multi-column list with Gall counts, not a wide table.
- Long lists paginate: 48 photos or 50 rows a page; sorting, filtering or switching view returns to page 1. A taxon with more than 150 Galls opens on the Table view.
- One name filter narrows every list on the page, and one sort orders every table. Headings count what is shown, "N of M" while narrowed.
- A place page is the same shape: its stats, the range map with its sub-places beside it, then its Galls.

### Plant pages

A genus or family of Hosts. Hosts rarely have photos and Trait filters don't apply.

```
site_shell
  page_header       crumbs · title · Genus · Host plants · common name · Identify a gall on …
  stats             Galls · Species · Species with galls · Gallformer genera
  main              section Species: data_table (Species · Common name · Galls, sorted by Galls) with a name filter
  rail (narrow)     panel: Gallformer genera on it, with counts (each filters the Species table) · panel: Galls on the genus as a whole
```

### Home page

The page with the most personality, in the brand's own voice: the display headline, the ID tool's first step on the sky band, the counts as a sentence beside the `cynipid_mark`, a large Gall to meet, then the Gallformer groups and Host genera as `category_tile`s.

### Admin list

```
admin_shell
  page_header      title · count · primary action (if any)
  toolbar          search_field · filters · count
  data_table       one row per record; row click opens it
  pagination
```

### Admin edit page

```
admin_shell
  page_header      crumbs · title · chips · meta (created, updated, save state) · actions (View public page ↗)
  main column (max-w-form)              rail (300px)
    section · field rows …               panels: facts about the record, what refers to it, danger zone
```

- Sections are headings on rules, with `field`s in the `:row` layout.
- Facts about the record (rank, kingdom, children, where it's used, why it can't be deleted) go in the rail, not in the form.
- Destructive actions live in a `:danger` panel at the bottom of the rail and confirm through a `dialog`.

### Review

The import review: one Source's questions, one at a time, with its progress and Approve beside it.

```
admin_shell
  page_header      Source title
  main column       view switch · Saved notice · review_card (one question, a batch, the hedged statements, or the Facts)
  rail              Source · progress · stages · what's next · Approve and Deny
```

- The card asks one question with the answers in one list: the suggested answer is marked and takes one click; one that needs input opens in place; the Source's words are beside them.
- The Everything view lists every open question by section, then the answered ones, each opening onto the same card.
- "What approving will add", with the Facts and edits, is the last step before Approve.

## Interaction patterns

### Saving

Curators edit inline on the public pages with Edit on. Every edit, Fact or editorial, collects in the curator's change tray (saved with their account, shown on every page while it holds changes) and is applied through Review and apply, where evidence is asked once per change set. Admin content that isn't on a public page (glossary, articles, keys, vocabulary, users) keeps its forms.

### Empty states

Say what would be here and how to get it there: "No synonyms. Add one below." Never a bare "None" in a box, and never an empty table with headers.

### Loading

LiveView navigation shows the top loading bar. A region that loads after the page (a map, a chart) keeps the room of what's coming, so nothing jumps; a wait the reader watches gets a `loading_spinner` with its words.

### Confirmation

Ask only before something destructive or hard to undo. The dialog names the thing and the consequence ("Delete the taxon Acanthaceae? Its 3 synonyms are deleted with it.") and the button repeats the verb ("Delete taxon"). Reversible actions don't confirm.

### Errors

Say what went wrong and how to fix it, next to where it happened: field errors under the field, page errors as a `:danger` notice at the top of the main column. No apologies, no codes in the main text.

### Bulk actions

Select rows (checkboxes in a `data_table`), and the toolbar shows what will happen to them ("Accept 7 proposed answers"). Rows a bulk action skips say why.

### Keyboard

`/` or `s` opens the command palette. In lists and review rows, ↑ ↓ move, Enter opens, Escape closes. Every action reachable by mouse is reachable by keyboard.
