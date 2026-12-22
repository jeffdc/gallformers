# Components: Shell and page structure

Part of the [component catalog](../components.md): what each component is for and when to use something else. The rules are in [DESIGN.md](../../../DESIGN.md).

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
