# Taxogall: settled decisions (do not reopen)

Part of the [Taxogall plan](README.md): the decisions the work needs beyond the domain and architecture docs.

The domain's language and its settled rules are in [domain-model.md](../domain/domain-model.md) and aren't repeated here: Galls and their names, taxonomy and the curator gate, plants, taxonomic acts, Sources and Facts (newer work wins, standings, attribution, the two Gallformers Sources, what is a Fact and what is editorial), ranges, Traits and generations, and Relationships. The system as built is in [the architecture docs](../architecture/README.md). This section holds what the work needs beyond them.

**One write path** (Jeff, 2026-11-12; [decision](../architecture/decisions.md#structure) and rule S5, not yet built in full):

- For any data, exactly two ways in: one editing screen in the UI, and the import. Both call the same code to validate, write and read it.
- A curator's edit is an ingestion: a small package under the Gallformers Source, through the same code path and rules as a paper's import. Edits collect in the curator's change set and apply when the curator applies it (`Gallformers.Curation`).
- Manual editing is either correcting how an accepted Source was read, under that Source's authority and at its date, or a change under Gallformers' authority. A Gallformers curator can do anything under the Gallformers Source, including changing a Gall's Inducer, generation and descriptions, creating a Gall, and setting a range to "only here".
- Replay is mechanical: every write goes through its one path, so replay re-applies the same writes in order, with no per-kind replay code.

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
