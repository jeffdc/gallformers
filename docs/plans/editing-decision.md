# Editing: the decision brief

Child 2's first decision ([design-and-ui](../taxogall/design-and-ui.md#editing)), settled before Review cleanup (child 4) starts. Checked against the code at `e3ef10e2`, 2026-11-30. Four questions, each with a recommendation; mark up your answers inline. Mockups of the changed screens follow once the approach is settled; the tour at the end shows today's real screens.

Already settled, not reopened: for any data, two ways in, its one editing screen and the import, on the same writers; a curator's edit is a small Gallformers package held in the change set until applied; a manual edit is either a fix of how a Source was read (its authority, its date) or a Gallformers change (today's date); Facts are overridden, never edited.

## Where editing stands

About 18 surfaces write domain data, with three behaviours:

- **Held in the tray**, applied as a Gallformers package (Fact edits) or written straight through on apply (editorial fields, plant edits, notes, photos).
- **Saved at once and logged for replay**: the taxonomy admin, "Based on which Source?" (`BasisPicker`), New Taxon, `/admin/host-range`, the iNat taxon panel, the Source editor, the admin Source page's corrections, the review's questions, deletes and merges.
- **Saved at once with no replay entry**: a Gall's name parts and editorial fields, the ID note, and every image (images aren't audited either; a deleted image leaves no record at all).

| Data | Where it's edited today |
|---|---|
| Gall Host, Traits, places | Fact inspector (tray); "Fix our reading" (tray); admin Source page correction (at once); review Facts page (before approval); review questions; Add from observation (tray); merges |
| Gall Inducer | No direct edit. Changed by split answers, the admin Source page's withdraw, the review's Drop, merges |
| Gall generation, creating a Gall | Only by a review answer ("new Gall of generation X") |
| Gall name parts, code, editorial fields | Gall page editor (tray; not replay-logged) |
| ID note | Gall page (at once; not replay-logged) |
| Gall photos | Photo manager with its own iNat import (at once; unaudited); Add from observation (tray) |
| Descriptions, Relationships | No UI |
| Plant name, synonyms | Host page (tray); taxonomy admin (at once); iNat panel (at once); review Host questions (at once, synonyms and WCVP plants only) |
| Plant common names, placement, flags, photos | Taxonomy admin only (at once; its photo panel serves every taxon) |
| Plant range | Host page Range… (tray, and it drops a WCVP link staged by "Refresh"); taxonomy admin Save and Sync from WCVP; New Taxon by name and from POWO-WCVP; `/admin/host-range`; the review's WCVP plant add |
| Non-plant name, placement, synonyms | `BasisPicker` on the species page, taxonomy admin, its multi-move and New Taxon (at once, accepted at once, credited to a held paper at its date, a new citation, or Gallformers today); taxonomy queue; a taxonomic reading fix on the admin Source page (at once); iNat import (the day's iNaturalist Source); the taxonomy admin's iNat link |
| Source records | Source editor (at once; no delete) |
| Deletes, merges | Gall page, Host page, taxonomy admin (at once, never the tray) |

What the 2026-11-12 inventory in the backlog got wrong: there are about 18 surfaces, not seven; the Gall dialog and the Host range editor are different editors; "Refresh from POWO-WCVP" writes nothing; the inspector already offers "only within"; `BasisPicker` also offers Gallformers' own position and a new citation; `Import.SourceCorrections` is retired (replay only) and corrections are now reading-fix packages, so "Accept it now" accepts inside the package's apply, with no `:taxonomic_decision` entry; "Facts are never edited" holds for Fact rows, but a newer Gallformers statement overwrites Gallformers' previous attribution on the same Fact, the old one kept only in the audit.

## 1. The editing approach

**Recommended: one edit model, everything through the tray, one page per kind.**

- **a. Every curator edit goes through the tray**, whatever it touches: Facts, editorial fields, the ID note, photos, plant data, non-plant taxonomy, Source records, deletes and merges. Nothing on a page saves at once. On apply, each item goes through its kind's one writer, and every writer is replay-logged and audited (images included). The review stays the other way in, for a Source's package.
- **b. Two authorities, chosen in one control on every edit**: Gallformers (today), or "Fix our reading of {Source}" (its authority, its date). `BasisPicker`'s three options fold into these: a held paper becomes a reading fix of that paper with "Accept it now"; a new citation becomes a new Source carrying its one statement; Gallformers' own position is a Gallformers edit. `BasisPicker` and its immediate path retire.
- **c. One screen per kind, the public page in Edit mode**:
  - Gall → the Gall page, gaining the Inducer, the generation and "New Gall".
  - Plant → the Host page, taking over common names, placement, flags, photos and the one range editor from the taxonomy admin.
  - Non-plant taxon → its species or rank page.
  - Source record → the admin Source page.
  - The taxonomy admin becomes the tree to find and move things, its edit form retired (its rows open the taxon's page). Bulk WCVP syncs and the iNat panel are imports (WCVP and iNaturalist are Sources), not screens: the plants decision settles how they're gated.
- **d. Inside a page**: Fact-backed values are edited in the inspector; editorial fields in place, styled apart from Facts; structural acts (create, move, merge, split, delete) are page actions that land in the tray.

Alternatives: keep immediate saves for taxonomy and structural acts (fewer tray items, but two behaviours on one page, which you rejected on 2026-11-07); keep the taxonomy admin as a second editor for experts (two screens per kind, against the settled rule).

Your call:

- **Bulk moves**: the taxonomy admin's multi-move edits placement on a second screen. Keep it as the one bulk tool (it puts N moves in the tray), or drop it?
- **The admin Source page's Facts list**: it is a second place to fix readings. Keep it as a list whose rows open the inspector (one editor, two ways to reach it), or remove the fixes from it?
- **The inspector's Gallformers block**: pinned first (today), last (readers see the literature first), or **in date order like every other Source (recommended)**. Date order shows readers the rule that decides (newer work wins), and in Edit mode a Gallformers statement about to be made is the newest, so its block and actions sit first anyway.

## 2. What can be undone

Today only review answers have Undo, before the Source is approved. Recommended, case by case:

| Action | Recommended | Why |
|---|---|---|
| Any edit before apply | Take it out of the tray (exists, per item or all) | The tray is the undo window |
| Review answers | Keep today's Undo, until the Source is approved | Built and working; the curation rules below refine it |
| Taxonomy queue accept or decline | Keep reopen (exists), with a UI for taxonomy edits too | `reopen_taxonomic_statement/2` has no caller from the pages |
| An applied edit (Fact, editorial, plant, taxonomy) | No Undo: correct it with a new edit from the Fact's history in the inspector | Facts are overridden, not removed; a reversal would rewrite history and replay, and needs a reverse writer per kind |
| Applied deletes and merges | No Undo; they wait in the tray first, with what they'll do spelled out | Reversing means rebuilding rows from the audit; images are gone |
| Image deletes | Through the tray, audited, replayed, the S3 file removed only after apply | Today nothing records them |

Alternative: a time-limited Undo of an applied change set, restoring the audit's old values. It needs a reverse writer per kind, undo entries in replay, and a rule for edits made since; not worth it at this team size.

## 3. The three curation rules awaiting you

Each is in [design-and-ui](../taxogall/design-and-ui.md#curation-rules) with its alternative. Recommended: keep all three.

- **Undo refuses some kinds of decision** (made before decisions recorded their changes, accepted splits, lumps, vocabulary-wide Trait-term decisions, questions closed as history). Each refusal says where to change it instead. Building reversals (recreating a lumped taxon, moving split Galls back) costs far more than these rare cases.
- **Any admin can undo anyone's decision.** Fits the rest: no locks, no sign-off, a small team on Discord.
- **A correction to a taxonomic statement awaits a curator unless "Accept it now" is ticked.** It still holds, but now runs inside the reading-fix package's apply (the rule's text in the child doc needs that update). Under 1b it becomes how a curator credits a held paper.

## 4. Creating a taxon at a name decision, with packages that apply all or nothing

The conflict: you decided a new taxon is created when the curator decides (credited to the Source under review), and that a package applies all or nothing. Today a Source's package has two batches (taxonomy, then Gall) that commit separately; nothing needs them to, as `preview_package/2` already runs both in one rolled-back transaction. A Source row doesn't exist until its package applies, so nothing can be credited to it at decide time.

**Recommended:**

- The decision creates the taxon as a tree edit, logged in its `carried_out`, so Undo removes it while the Source isn't approved (as Host plants added from WCVP work today).
- The Source's name and placement statements for that taxon come with its package at apply, accepted as for a taxon the import creates.
- Both batches apply in one transaction at approval, holds checked first, as the preview does; a package-level replay entry replaces the per-batch ones.
- Names the Source itself presents as new (no question, so no decision) are still created at apply, inside that transaction.
- Denying a package removes the taxa its decisions created, unless something else uses them since.

What this changes elsewhere: Review cleanup's "nothing is created at apply time" becomes "nothing a curator decides is created at apply time"; its non-plant creation goes through the tree writer instead of `Import.TaxonomyStatements.record/3`, which removes its contradiction with One write path retiring `TaxonomyStatements`; `deny_batch` goes (a package is denied whole).

Alternatives: the creation as its own small package applied at once (a third, nested package kind, and the Source would have to exist at decide time); or every creation staged until apply (simple atomicity, but reverses your decision 2, and a decided Host no longer resolves the Gall batch until approval).

## Tour: today's screens

With a curator login on dev:

1. A Gall page → Edit. Select a Host: the inspector, Gallformers' block first, Change / Deny / Fix our reading, all into the tray. The Photos panel and the ID note save at once despite the banner.
2. A Host page → Edit → Range…: into the tray. Then the same plant in `/admin/taxonomy/:id`: names, range and photos save at once.
3. A species page → Edit → rename: "Based on which Source?", saved and accepted at once.
4. `/admin/sources/:id`: the Facts list's corrections, applied at once as a reading-fix package.
5. The tray (bottom right) → Review and apply.
