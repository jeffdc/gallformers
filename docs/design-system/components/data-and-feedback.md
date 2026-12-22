# Components: Data, feedback and overlays

Part of the [component catalog](../components.md): what each component is for and when to use something else. The rules are in [DESIGN.md](../../../DESIGN.md).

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

## Feedback

- **`notice`**: an inline message, one line where possible: `:info`, `:ok`, `:warn`, `:danger`. Page errors are a `:danger` notice at the top of the main column; field errors go under the field.
- **`progress_bar`**: how far something has got, with the numbers in words beside it; segments show, say, decided then proposed.
- **`loading_spinner`**: a spinning ring with its words, on a page or in a button; **`loading_overlay`** covers a region with one.

## Overlays

- **`dialog`**: the one modal: a title, a body and actions; focus stays inside and returns to what opened it. A confirmation names the thing and the consequence, and its `danger` button repeats the verb; a typed-name confirmation is a form in its body.
- **`tooltip`**: a short explanation on hover or keyboard focus. It doesn't show on touch screens, so nothing may depend on it.
