# Components

Which component covers each need: its job, when to use it, and when to use something else. The rules they follow are in [DESIGN.md](../../DESIGN.md); attributes and slots are in each component's `attr`/`slot` declarations and `@doc`; the style guide at `/dev/design-system` shows each one in light and dark. A component that almost fits is extended here, never restyled on the page; a need nothing covers is proposed to the maintainer (DESIGN.md, Changing the system).

## Which one?

| Need | Use | Not |
|---|---|---|
| A region of a page | `section` | `panel`, which is one object |
| Tabs that are separate pages | `tab_nav` | `chip_nav` (filters that are pages), `segmented_switch` (how one region shows) |
| A message in the page | `notice` | a flash (after an action), `dialog` (a decision) |
| Rows of records | `data_table` | `fact_list` (label/value pairs), `name_list` (names alone) |
| Going anywhere | the command palette | `search_field` (narrowing a list), `typeahead` (picking a record) |
| One choice among described options | `radio_card` | `segmented_switch` or a select (short choices) |
| A state or category label | `chip` | colored text of your own |

## Shell

- **`site_shell`** (`Layouts.app`): the public page frame: the sticky sky header (wordmark, Identify, the Browse and Resources menus, the `palette_trigger`, the account menu or Log in, the `theme_switch`), the page at Reading density, and the footer, never fixed. Its `subheader` slot holds `region_scope`. `site_header` and `site_footer` are its parts.
- **`admin_shell`** (`Layouts.admin`): the admin frame: a sidebar (Dashboard, Review with its count, Changes, Taxonomy, Sources, Host ranges; Glossary, Articles, Keys, Vocabulary; the role-restricted Users, Jobs and Ops; My profile, View public site), a top bar (palette trigger, user, Log out, theme switch) and the page at Working density. The current item has a maroon inset bar.
- **Command palette** (`GallformersWeb.PaletteLive`, rendered once by the root layout): search and go anywhere, opened by a `palette_trigger` or the keys `/` and `s`: Go to shortcuts, the curator's tray and commands, and results by kind. The header has no search box of its own.
- **`palette_trigger`** and **`theme_switch`**: the palette's button, drawn as a search field (a search icon on phones), and the Match my device, Light or Dark menu. Only in the shells.
- **`flash_group`** and **`flash`**: the toasts the server sends after an action ("Saved"). The shells render them; pages put a message in the flash.

## Page structure

- **`page_header`**: the top of every page: breadcrumb, the title (the page's only `h1`; `name` for a scientific name), chips, one meta line and actions. Never a title anywhere else, and no "Editing …" prefix.
- **`section`**: a part of a page: a heading on a rule with a muted count and an aside (sort, filter, action), then its content. Not a box. Every page region; never wrapped in a panel.
- **`panel`**: one separate object on a bordered surface (a review item, the ID Notes, a box in a rail); `:info` for Gallformers' own notes, `:danger` for a destructive zone. Never a page region.
- **`rail`**: the side column of a detail page (`:wide`) or an admin edit page (`:narrow`), in a `gf-with-rail` grid. Facts about the record go here, its content in the main column.
- **`tab_nav`**: tabs that are links, each its own page (Browse; a rank page's Galls and children), right under the `page_header`. Nothing covers tabs that switch content within a page: propose one when a page needs it.
- **`prose`**: running text: rendered Markdown (articles, ID Notes, a Source's text, glossary terms linked) or a page's own long-form markup. It sets no width; put it in a `max-w-text` column.

## Data

- **`data_table`**: the one table: single-line rows, sortable heads, numeric columns, row links, selection, row tints by state, an empty slot; columns empty for every row drop out, and a narrow container scrolls it. Not for names alone (`name_list`) or label/value pairs (`fact_list`).
- **`fact_list`**: label/value pairs in up to three columns (a Gall's Traits) or inline (a record's facts in a rail); missing values collect into one "Not recorded" line.
- **`name_list`**: short names flowing down into columns (Hosts, a Source's Galls, families), never a one-column table.
- **`chip`**: a small labelled state or category, each variant with one meaning: `:ok` done, `:warn` in progress or needs a look, `:danger` conflict or error, `:info` a neutral fact, `:rank` a rank, `:neutral` a category, `:count` a number that needs you, `:recommended` the recommended answer. `on_remove` makes it a removable pick. Never decoration, never color without a word.
- **`stat`**: a number with a label (3,976 Galls), optionally a link, where the figures are the point: the summaries of rank and place pages, and analytics.
- **`empty_state`**: what a list or region says when it has nothing: what would be here and, when possible, the action that adds the first one. Quiet text, no box.
- **`bar_chart`**: a bar chart drawn on the server as SVG, with a legend and a hidden table for screen readers, for counts over time (analytics).
- **`share_list`**: shares of a whole, one row each with a bar, the percentage and the count (analytics' devices and browsers).
- **`record_metadata`**: the created and updated line at the foot of a detail page's rail. Other facts about a record go in a `fact_list`.
- **`see_also`**: text links searching iNaturalist, BugGuide (Galls), Google Scholar and BHL for a name, in a detail page's rail.

## Domain

- **`taxon_name`**: a name with correct italics: the binomial and infraspecific names italic; rank words, authorities, the generation and ranks above genus upright. Every scientific name on screen goes through it.
- **`gall_name`**: a Gall's name as a reader sees it: a described Gall's through `taxon_name`, an undescribed Gall's by what it is ("Undescribed red bud gall"), the placeholder in its title.
- **`gall_summary`**: one sentence of where a Gall is found, on which Hosts and when (search results, the home page's random Gall).
- **`gall_card`**: a Gall in a photo grid (`gf-photo-grid`): the square photo, the name and one line of what tells it apart, the whole card one link. Photos stay large: a wider screen adds columns.
- **`category_tile`**: a group of Galls to browse into (a Host genus, a Gallformer group) with a photo and a count, as a row or a tile (the home page).
- **`family_card`**: a family on a Browse page with its counts and largest genera, opening in place to every genus and its Galls or plants: it is also the browse tree.
- **`photo_viewer`**: the photos of a Gall, Host or Source: one large photo shown whole with its own caption and credit, thumbnails, a full-size view and a details dialog. The admin image manager is separate.
- **`range_map`** and **`range_map_legend`**: the possible-range map, as a rail card framed on the native range with Enlarge, or a large map, with its one-line legend and caveat; also the range editors' map.
- **`source_entry`**: one Source as it relates to a page: year, title, authors and the start of its text, opening in place to the whole excerpt and its license. `pinned` sets the ID Notes above the list.
- **`source_quote`**: what a Source wrote, in Source Serif, with its page. Wherever the literature's own words appear.
- **`source_dates`**: when a Source came to Gallformers and when it was last updated.
- **`cynipid_mark`**: Gallformers' cynipid drawing, as decoration in the text color, once on a page at most.
- **`article_card`**: an article in the Articles list: a topic-tinted band with an icon, the title, a preview and a meta line; `featured` lays it out wide.
- **`change_entry`**: one curator change: who did what from which Source, what it touched and what happened to its Facts, each with View and Edit (the admin dashboard, the Changes page).
- **`glossary_tooltip`**: a glossary term inside a name ("(agamic)"): a link to its entry with the definition in a `tooltip`. Markdown's glossary terms are the same markup.

## Facts

- **`fact_ref`**: a Fact-backed value on a page (an Inducer, a Host, a Trait value, a range place, a common name), dotted-underlined, opening the `fact_inspector`. Nothing else draws a dotted underline. A page with them shows readers a dismissible hint once ("Underlined values show the Sources that state them"); `proposed` marks a value an open action would add.
- **`fact_inspector`**: who says so about one Fact: its kind, value, standing, one block per Source (Gallformers first, then newest first) and its history; in Edit mode each block holds its actions. Placed by `gf-sheet`, in the rail's place on wide screens and a bottom sheet on phones. Also the new-Fact and from-observation forms.
- **`facts_view`**: a Source's Facts (or one Gall's) by Gall and category, one row each with its mark and quotes: the review's Facts page, the Source pages, and the Gall page's full record.
- **`facts_taxonomy`**: the taxonomy changes a Source's approval creates, each act with its decision, beside `facts_view`.
- **`facts_filter`** and **`facts_readiness`**: the Facts page's counts as filter chips, and its line saying whether the Source is ready to approve.
- **`fact_editor`**: the form of an edit open on one Fact, under it: what the edit does, a taxon search or the Trait's values as needed, the note, Save and Cancel.
- **`taxonomic_position`**: where a taxon stands in the Sources (placement and name, each with the deciding Source, and the papers that disagree), on the species page.

## Editing

Curators edit on the pages themselves with Edit on (`?edit`); every change collects in their tray and is applied through Review and apply.

- **`edit_toggle`**: Edit mode's switch in a page header, for admins: "Edit", or "Editing · Done".
- **`edit_scope`**: with Edit on, what isn't edited here: `:elsewhere` (with Open ↗) or `:follows` (follows from other data).
- **`change_tray`**: pinned at the foot of every page while the tray holds changes (`GallformersWeb.TrayLive`): the count, a chip per authority (Gallformers, a Source whose reading is fixed, editorial), the changes, Discard and Review and apply.
- **`review_apply`**: the Review and apply dialog's body: a section per authority saying what applying it does, each change with its flags, Apply and Take out, the evidence asked once, and Apply all.

## Actions and navigation

- **`button`**: a `<button>` or a link: `primary` (maroon fill, one per region), `secondary` (the default), `ghost` (low emphasis), `danger` (destructive, confirmed through a dialog), `link` (a quiet text action in running content: "+ Add a host"). Sizes `"sm"` and `"md"` (the default, following density); `"lg"` is retiring and renders as `"md"`. `link` is not for navigation or a form's main action.
- **`menu`**: a button opening a list of links or actions (Browse, Resources, the account menu, a row's actions).
- **`segmented_switch`**: a few exclusive choices as one joined row (Photos | Table), for how a region shows or a mode of clicking; not page tabs (`tab_nav`) or a form value.
- **`chip_nav`**: links as a row of chips, for filters that are their own pages (the Articles list's topics).
- **`link_tile`**: a small tile linking to another part of the site, for a "More to read" row.
- **`pagination`**: previous, next, the page and the total, under a long list.
- **`admin_edit_link`**: a rank page's Edit button to the taxon in the taxonomy admin, for admins. Pages with an Edit mode use `edit_toggle`.

## Forms

- **`form`**: Phoenix's form with Enter kept from submitting, so a typeahead's Enter picks rather than saves. Every form uses it.
- **`field`**: a control's label, help and errors, stacked (public forms) or in a row (admin edit pages), with an optional "Saved". For a control `input` doesn't render.
- **`input`**: the form control (text, `select`, `textarea`, `checkbox` …) with its label and errors. A file input takes `.gf-file`.
- **`toggle`**: a switch for a setting that takes effect at once.
- **`search_field`**: a search input with a clear button and an optional key hint, for narrowing a list or page.
- **`typeahead`**: find one record by name and pick it (a Host, a taxon, a Source), with grouped results and keyboard support.
- **`file_drop`**: where to drop or choose files, as a box or a row, inside an upload hook's element (`ImageUpload`, `ContentImageUpload`). One file in a form takes the file input instead.
- **`radio_card`**: one option of a question as a card: a radio or checkbox, what it does, its follow-up input once chosen; plain, recommended or chosen, in a `role="radiogroup"`.
- **`filter_select`**: one filter in the ID page's filter row, a select with counts per option or a multi-value filter with Any/All, keeping the ID page's filter behavior exactly.
- **`facet_group`**: a filter with counts per option, zero counts dimmed, the rest behind "Show N more" (the rank pages' Galls).
- **`selectable_tree`**: items in groups with tristate checkboxes, expand and select-all, for picking many (a Host range's POWO differences).
- **`drill_down_panel`**: the slide-in panel for a country's subdivisions in the range editors.
- **`region_scope`**: the bar under the site header scoping a page to a continent, remembered in the browser (the ID tool, search).

## Feedback

- **`notice`**: an inline message, one line where possible: `:info`, `:ok`, `:warn`, `:danger`. Page errors are a `:danger` notice at the top of the main column; field errors go under the field.
- **`progress_bar`**: how far something has got, with the numbers in words beside it; segments show, say, decided then proposed.
- **`loading_spinner`**: a spinning ring with its words, on a page or in a button; **`loading_overlay`** covers a region with one.

## Overlays

- **`dialog`**: the one modal: a title, a body and actions; focus stays inside and returns to what opened it. A confirmation names the thing and the consequence, and its `danger` button repeats the verb; a typed-name confirmation is a form in its body.
- **`tooltip`**: a short explanation on hover or keyboard focus. It doesn't show on touch screens, so nothing may depend on it.

## Content

- **`key_couplet`**: one couplet of a dichotomous key, set as a printed key sets it: active, visited or unvisited. **`key_result`** is a result on its own.
- **`key_path`**: the path through a key: a rail panel on wide screens, a bar under the header on narrow ones.

## Rank pages

`RankPageComponents`, for the genus, family, section, place and Host pages (patterns.md, Rank pages).

- **`rank_galls`**: a rank's Galls: facets when there are enough, Photos | Table, `gall_card`s or a `data_table`, pagination, a heading counting what is shown.
- **`plant_table`**: a plant rank's species: name, common name and Galls, sortable.
- **`inducer_genera_panel`**: the Gallformer genera on a rank's plants, each a filter for the `plant_table`.
- **`galls_on_panel`**: the Galls recorded on a taxon as a whole, no species named.
- **`children_list`**: the taxa directly under a rank: a dense list in columns for Gallformers, a table for plants.

## Review

`ReviewComponents`, for the import review. The one-at-a-time review is a `review_rail` beside a `review_card`; the step pages are rows in `review_section`s under a `review_step_bar`.

| Component | Job |
|---|---|
| `review_card` | One unit of review, the one thing on the page: what it affects, the question, the Source's words, the answers. Kinds: question, batch, trait, hedges, facts. |
| `review_rail` | Beside it: the Source, progress, stages, what's next, Approve and Deny. |
| `review_option` | One answer as a `radio_card`; with `use`, taken in one click. Also "Based on which Source?". |
| `review_value_list` | A Trait's values with their definitions, to choose from. |
| `review_step_bar` | The step pages' sticky bar: each step with what's left, and Approve. |
| `review_step_overview`, `review_step_head`, `review_step_foot`, `review_step_done` | The steps at a glance; a step page's head, foot and finished line. |
| `review_source_head`, `review_source_link`, `review_in_progress_link` | A Source's head on its review pages; links to it and to its review in progress. |
| `review_section` | A collapsible card of questions with a count and a bulk action. |
| `review_question_row`, `review_row` | A question's row, opening to its detail; the older compact row (vocabulary page). |
| `review_ask` | The question in plain words. |
| `review_quote`, `review_passage` | A quote from the Source; the passage around it. |
| `review_read_source`, `review_reader` | "Read the Source ▸" and the reader panel, with a find box. |
| `review_decide_bar`, `review_decided` | Decide; what was decided, and by whom. |
| `review_notes`, `review_note_list` | A question's notes and the box to add one. |
| `review_chips` | What a Gallformers note adds and set aside. |
| `review_voices`, `review_definitions`, `review_term_gall` | The producer's and checker's cases; the values in play; one Gall a Trait term covers. |
| `review_comparison`, `review_gall_comparison` | A name several species hold, compared; a candidate Gall against the Source. |
| `review_identity`, `review_alias` | A taxon answer's identity line; whether it holds the Source's name. |
| `review_wcvp_panel`, `review_new_plant` | What WCVP holds for a Host name; creating a plant nobody holds. |
| `review_settle_list` | Statements a chosen Gall disagrees with, each kept, left out or moved. |
| `review_segmented` | A small row of radio choices for a follow-up. |
| `review_stat`, `review_tag`, `review_progress` | A count in a Source's summary; a neutral `chip`; a segmented `progress_bar`. |
| `review_disclosure`, `review_technical` | Details behind a summary line; refs and codes, for debugging. |
| `inat_taxon_panel` | A taxon from iNaturalist brought into the tree (state in `GallformersWeb.Admin.InatTaxonPanel`), placed by `gf-sheet`; the review and the New Taxon page. |

## Older components

Still called, but new code uses something else.

- **`alert`**: `notice`.
- **`dangerous_delete_modal`** and **`discard_confirm_modal`** (`Admin.FormHelpers`): a `dialog`, with a typed name as a form in its body where one is needed.
- **`search_input`**: `search_field`.
- **`multi_select_dropdown`** and **`multi_select_typeahead`**: pickers for several items (the article form, the ID page, `filter_select`). Picking several by name is a change to `typeahead`, proposed to the maintainer.
