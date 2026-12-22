# Components

Which component covers each need: its job, when to use it, and when to use something else. The rules they follow are in [DESIGN.md](../../DESIGN.md); attributes and slots are in each component's `attr`/`slot` declarations and `@doc`; the style guide at `/dev/design-system` shows each one in light and dark. A component that almost fits is extended here, never restyled on the page; a need nothing covers is proposed to the maintainer ([Changing the system](../../.impeccable/design-full.md#changing-the-system)).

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

## Where each one is described

Each group's file says what its components are for and when to use another. Read the one your need falls in.

- **[Shell and page structure](components/shell-and-page.md)**: `site_shell`, `admin_shell`, the command palette, `palette_trigger`, `theme_switch`, `flash_group`, `flash`, `page_header`, `section`, `panel`, `rail`, `tab_nav`, `prose`.
- **[Data, feedback and overlays](components/data-and-feedback.md)**: `data_table`, `fact_list`, `name_list`, `chip`, `stat`, `empty_state`, `bar_chart`, `share_list`, `record_metadata`, `see_also`, `notice`, `progress_bar`, `loading_spinner`, `loading_overlay`, `dialog`, `tooltip`.
- **[Domain and Facts](components/domain-and-facts.md)**: `taxon_name`, `gall_name`, `gall_summary`, `gall_card`, `category_tile`, `family_card`, `photo_viewer`, `range_map`, `range_map_legend`, `source_entry`, `source_quote`, `source_dates`, `cynipid_mark`, `article_card`, `change_entry`, `glossary_tooltip`, `fact_ref`, `fact_inspector`, `facts_view`, `facts_taxonomy`, `facts_filter`, `facts_readiness`, `fact_editor`, `taxonomic_position`, `key_couplet`, `key_result`, `key_path`.
- **[Editing, actions and forms](components/editing-and-forms.md)**: `edit_toggle`, `edit_scope`, `change_tray`, `review_apply`, `button`, `menu`, `segmented_switch`, `chip_nav`, `link_tile`, `pagination`, `admin_edit_link`, `form`, `field`, `input`, `toggle`, `search_field`, `typeahead`, `file_drop`, `radio_card`, `filter_select`, `facet_group`, `selectable_tree`, `drill_down_panel`, `region_scope`.
- **[Rank pages](components/rank-pages.md)**: `rank_galls`, `plant_table`, `inducer_genera_panel`, `galls_on_panel`, `children_list`.
- **[Review](components/review.md)**: the `review_*` components (`ReviewComponents`, for the import review) and `inat_taxon_panel`.

## Older components

Still called, but new code uses something else.

- **`alert`**: `notice`.
- **`dangerous_delete_modal`** and **`discard_confirm_modal`** (`Admin.FormHelpers`): a `dialog`, with a typed name as a form in its body where one is needed.
- **`search_input`**: `search_field`.
- **`multi_select_dropdown`** and **`multi_select_typeahead`**: pickers for several items (the article form, the ID page, `filter_select`). Picking several by name is a change to `typeahead`, proposed to the maintainer.
