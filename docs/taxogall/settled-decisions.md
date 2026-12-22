# Taxogall: settled decisions (do not reopen)

Part of the [Taxogall plan](README.md): the decisions the work needs beyond the domain and architecture docs.

The domain's language and its settled rules are in [domain-model.md](../domain/domain-model.md) and aren't repeated here: Galls and their names, taxonomy and the curator gate, plants, taxonomic acts, Sources and Facts (newer work wins, standings, attribution, the two Gallformers Sources, what is a Fact and what is editorial), ranges, Traits and generations, and Relationships. The system as built is in [the architecture docs](../architecture/README.md). This section holds what the work needs beyond them.

**One write path** (Jeff, 2026-11-12; [decision](../architecture/decisions.md#structure) and rule S5, not yet built in full):

- For any data, exactly two ways in: one editing screen in the UI, and the import. Both call the same code to validate, write and read it.
- A curator's edit is an ingestion: a small package under the Gallformers Source, through the same code path and rules as a paper's import. Edits collect in the curator's change set and apply when the curator applies it (`Gallformers.Curation`).
- Manual editing is either correcting how an accepted Source was read, under that Source's authority and at its date, or a change under Gallformers' authority. A Gallformers curator can do anything under the Gallformers Source, including changing a Gall's Inducer, generation and descriptions, creating a Gall, and setting a range to "only here".
- Replay is mechanical: every write goes through its one path, so replay re-applies the same writes in order, with no per-kind replay code.

**Editing** (Jeff, 2026-12-22; not yet built in full):

- **Every curator edit goes through the tray**, whatever it touches: Facts, editorial fields, the ID note, photos, plant data, non-plant taxonomy, Source records, deletes and merges. Nothing on a page saves at once. On apply, each item goes through its kind's one writer, audited and replayable, images included. The review is the other way in, for a Source's package.
- **Every edit has one of two authorities, chosen in one control**: Gallformers (today), or "Fix our reading of {Source}" (its authority, its date). "Based on which Source?" folds into these and is retired: a held paper becomes a reading fix of it with "Accept it now", a new citation becomes a new Source carrying its one statement, and Gallformers' own position is a Gallformers edit.
- **One screen per kind, the public page in Edit mode**: a Gall on the Gall page (gaining the Inducer, the generation and "New Gall"); a plant on the Host page (taking common names, placement, flags, photos and the one range editor from the taxonomy admin); a non-plant taxon on its species or rank page; a Source record on the admin Source page. The taxonomy admin becomes the tree to find and move things, without an edit form; its multi-move stays as the one bulk tool and puts its moves in the tray. Bulk WCVP syncs and the iNaturalist panel are imports, not screens.
- **Inside a page**: Fact-backed values are edited in the Fact inspector, editorial fields in place and styled apart from Facts, and structural acts (create, move, merge, split, delete) are page actions that land in the tray. The admin Source page's Facts list stays, its rows opening the same inspector. Gallformers' block in the inspector sits in date order with the other Sources, so readers see the rule that decides (newer work wins).
- **Undo ends at apply.** Before it, an edit is taken out of the tray. After it, an edit is corrected by a new one, since a reversal would rewrite history and need a reverse writer per kind. Applied deletes and merges are final, so the tray spells out what they will do; a deleted image's file is removed only after apply. Review answers keep their Undo until the Source is approved, and an accepted or declined taxonomic statement can be reopened, with a control on the taxonomy pages too.
- **The three curation rules already built are kept** ([design-and-ui](design-and-ui.md#curation-rules)): Undo refuses some kinds of decision and says where to change them instead; any admin can undo anyone's decision; a correction to a taxonomic statement awaits a curator unless "Accept it now" is ticked.
- **A package applies all or nothing, and a name decision still creates its taxon at once.** The decision creates the taxon as a tree edit logged in its `carried_out`, so it can be used straight away and Undo removes it while the Source isn't approved. The Source's name and placement statements for it come with the package at approval, accepted as for a taxon the import creates, because the Source has no record to credit until its package applies. The taxonomy and Gall batches apply in one transaction, holds checked first, with one replay entry for the package. Names the Source itself presents as new, which raise no question, are still created at apply, inside that transaction. Denying a package removes the taxa its decisions created, unless something else uses them since; a package is denied whole.

**Built, and described in the architecture docs** rather than here: the audit layer, the two systems and their isolation, synchronous change events, the ID sequence and crosswalk, a Fact's identity, and the taxon tree kept in step with the accepted Facts ([decisions](../architecture/decisions.md), [rules](../architecture/README.md#rules) S4 and S6, [Data](../architecture/README.md#data)). Today's taxonomy tree comes in as Gallformers legacy data.

**Dropped** (Jeff, 2026-11-16): the data-complete flags, a Gall's lead Source, and curator notes on Facts and taxa. What is a Fact and what is editorial is in the domain doc.

**Ranges** (Jeff, 2026-11-16) are in the domain doc. Places get PostGIS boundaries.

**The old site's data** (Jeff, 2026-11-12 and 11-15):

- All of it comes over as Gallformers legacy data: its Facts as packages through the same import path as any paper; what isn't a Fact (Gall skeletons, plants and their ranges, Source records, keys) copied directly, each kind through its one writer. The curated places in a Host's introduced range become legacy occurrence Facts (Jeff, 2026-11-16). The old season tags are dropped.
- The old notes are sorted by deterministic, repeatable code, never imported blindly. Undescribed-Gall notes are processed as Sources; pure ID notes become the Gall's ID Notes field, attached to no Source.

**The existing Sources** (Jeff, 2026-11-17): reprocess the scans, open, paywalled and website Sources (websites one cited page at a time), with a lookup pass for links that aren't the document; Gagné 2026 instead of 1989; Russo 2021 from an author PDF, with its excerpts as fallback; other copyright books stay as Sources with legacy citations until a manual-entry UI after release; drop the uncited Sources but one kept for its photos; merge the duplicates; replace the Sci-Hub links; keep excerpts, hidden per Gall once its package is approved; photos keep their credit.

**Getting a Source in** (Jeff, 2026-11-17 to 11-21; [decision](../architecture/decisions.md#platform)): curators collect, verify and convert documents on today's production site, so other curators can help now; conversion runs on a Fly Sprite. Jeff and Adam run the LLM stages locally on their own subscriptions against preview. Each stage writes once to the Source's folder in the shared private bucket, through signed URLs. The import contract is in `priv/import/` and [the producer guide's background](../import/producer-guide-background.md); the procedure is [source-intake.md](../../runbooks/source-intake.md).

**The old public API** (Jeff, 2026-11-16; [decision](../architecture/decisions.md#structure)): it has real users, so it's kept and released as `/api/v3` (3.0.0), with `/api/v2` returning 410 at release.

**Cutover** (Jeff, 2026-11-12; [decision](../architecture/decisions.md#structure)): real data is built on preview, then in production, never on a developer's machine. Sources are processed into a migrated production copy on preview. At cutover, production is migrated fresh and preview's work replayed onto it, so the live site stays editable meanwhile. Replay is rehearsed early onto a separate database, and the cutover until boring. Merging `taxogall` into `main` deploys at once, so the runbook guards against an accidental merge or deploy. The old tables stay until then, because the migration reads them.

**Scale isn't a risk:** about 10⁶ rows of Facts and attributions, with a generous ceiling of 10⁷.
