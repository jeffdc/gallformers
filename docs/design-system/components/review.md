# Components: Review

Part of the [component catalog](../components.md): what each component is for and when to use something else. The rules are in [DESIGN.md](../../../DESIGN.md).

## Review

`ReviewComponents`, for the import review. The one-at-a-time review is a `review_rail` beside a `review_card`; Everything lists questions in `review_question_row`s, and the other review pages (notes, taxonomy queue, Renames, Merges) use `review_section`s too.

| Component | Job |
|---|---|
| `review_card` | One unit of review, the one thing on the page: what it affects, the question, what to look for in the Source's words (`why`: a dispute's two sides), the Source's words, what we already have and what is missing (`known`, for a name we don't hold), the answers. Kinds: question, batch, trait, hedges (each group with "Leave the rest out", `on_leave`), facts. |
| `review_rail` | Beside it: the Source, progress, stages, what's next, Approve and Deny. |
| `review_option` | One answer as a `radio_card`; with `use`, taken in one click, a candidate saying why it matches, its details marked ✓ or ≠ against the Source's, and Open ↗. Also "Based on which Source?". |
| `review_value_list` | A Trait's values with their definitions, to choose from. |
| `review_source_link`, `review_in_progress_link` | Links from a Source's review or list to the Source in Gallformers, and to its review in progress. |
| `review_section` | A collapsible card of questions with a count and a bulk action (notes, taxonomy queue, Renames, Merges). |
| `review_question_row`, `review_row` | A question's row, opening to its detail; the older compact row (vocabulary page). |
| `review_ask` | The question in plain words. |
| `review_quote`, `review_passage` | A quote from the Source with its page, a table row under its column headings, with "Show the passage" and "Look at it in the Source"; the passage around it, the quoted words marked. |
| `review_read_source`, `review_reader` | "Read the Source ▸" and the reader panel: the whole text, one quote marked at a time, Previous and Next between them, with a find box. |
| `review_decide_bar`, `review_decided` | Decide; what was decided, and by whom. |
| `review_notes`, `review_note_list` | A question's notes and the box to add one. |
| `review_chips` | What a Gallformers note adds and set aside. |
| `review_voices`, `review_definitions`, `review_term_gall` | The checker's and producer's cases ("Why it was flagged", "Why it was kept"); the values in play; one Gall a Trait term covers. |
| `review_comparison`, `review_gall_comparison` | A name several species hold, compared; a candidate Gall against the Source. |
| `review_identity`, `review_alias` | A taxon answer's identity line; whether it holds the Source's name. |
| `review_wcvp_panel` | What WCVP holds for a Host name. |
| `review_segmented` | A small row of radio choices for a follow-up. |
| `review_stat`, `review_tag`, `review_progress` | A count in a Source's summary; a neutral `chip`; a segmented `progress_bar`. |
| `review_disclosure`, `review_technical` | Details behind a summary line; refs and codes, for debugging. |
| `inat_taxon_panel` | A taxon from iNaturalist brought into the tree (state in `GallformersWeb.Admin.InatTaxonPanel`), placed by `gf-sheet`; the review and the New Taxon page. |
