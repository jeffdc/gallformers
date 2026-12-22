# Components: Domain and Facts

Part of the [component catalog](../components.md): what each component is for and when to use something else. The rules are in [DESIGN.md](../../../DESIGN.md).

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

## Content

- **`key_couplet`**: one couplet of a dichotomous key, set as a printed key sets it: active, visited or unvisited. **`key_result`** is a result on its own.
- **`key_path`**: the path through a key: a rail panel on wide screens, a bar under the header on narrow ones.
