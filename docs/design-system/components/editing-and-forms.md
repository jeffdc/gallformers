# Components: Editing, actions and forms

Part of the [component catalog](../components.md): what each component is for and when to use something else. The rules are in [DESIGN.md](../../../DESIGN.md).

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
- **`typeahead`**: find one record by name and pick it (a Host, a taxon, a Source), with grouped results and keyboard support, and a `note` line after them (a place that couldn't be searched). A page gets its results from `GallformersWeb.Choices`.
- **`file_drop`**: where to drop or choose files, as a box or a row, inside an upload hook's element (`ImageUpload`, `ContentImageUpload`). One file in a form takes the file input instead.
- **`radio_card`**: one option of a question as a card: a radio or checkbox, what it does, its follow-up input once chosen; plain, recommended or chosen, in a `role="radiogroup"`.
- **`filter_select`**: one filter in the ID page's filter row, a select with counts per option or a multi-value filter with Any/All, keeping the ID page's filter behavior exactly.
- **`facet_group`**: a filter with counts per option, zero counts dimmed, the rest behind "Show N more" (the rank pages' Galls).
- **`selectable_tree`**: items in groups with tristate checkboxes, expand and select-all, for picking many (a Host range's POWO differences).
- **`drill_down_panel`**: the slide-in panel for a country's subdivisions in the range editors.
- **`region_scope`**: the bar under the site header scoping a page to a continent, remembered in the browser (the ID tool, search).
