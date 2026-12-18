# Taxogall

Gallformers today treats everything as a species. Taxogall replaces that with Galls, Facts and Sources, built in place on the `taxogall` branch, and cuts production over to it. This doc is the high-level plan: goals, settled decisions, and the child plans with what each needs and where it stands. Each child plan has a doc in this folder holding its backlog, and gets its detail when it's next, not before (Jeff, 2026-11-26: the old tracker's up-front detail was "nuts and way too detailed to be useful").

## Goals

- **Document gall communities.** The Gall is the hub: typed Relationships to its Inducer, Host, Inquilines, Parasitoids and the rest, and to other Galls (alternate generations). The full taxonomy can be expressed, not only down to family. We document galls, not lookalikes (Jeff and Adam to curators, 2026-11-17).
- **Every Fact traces back to its Source** (2026-11-17). Facts are never edited or deleted: a newer Fact overrides an older one, which stays in the record. Gallformers is itself a Source. Errors are corrected with new Facts under the original Source's authority.
- **Curation is review.** An LLM reads a Source into a data package, code imports and validates it, and a curator reviews it, settles conflicts and applies it. Nothing changes on the site until a curator applies it. Humans stay responsible for what goes in (2026-11-17).
- **Tools for curators:** taxonomy imported inline from POWO/WCVP and iNaturalist; iNaturalist observations imported for photos and Facts; one place to edit each piece of data, as close as possible to its public view; edits held in a change set until the curator is done, one set spanning any part of the data (2026-11-17; how it works on `taxogall` today).
- **A self-curating system is the long-term goal** (Jeff, 2026-11-15): curation detects anomalies, proposes fixes and asks a human to approve. When a decision is close, choose the option that moves toward that.
- **One source of truth** (Jeff, 2026-11-15): each thing is written in one place and pointed to from everywhere else.

Done when:

- Production runs on the new back-end, and the old system is retired.
- Every existing Source has been dealt with as decided (below), and the Sources to be processed have been processed on preview and approved or denied by curators.
- The Gallformers notes have been handled, before release.
- Public taxon pages for non-plant taxa, the Gall merge workflow and iNat taxon IDs are done before release (Jeff, 2026-11-15).
- The cutover has been rehearsed until boring (timing, replay, rollback), production has been cut over in a maintenance window, the verification suite passes against production, and `taxogall` is merged to `main`.
- The release gates pass: ID-tool parity with today on a sample of real queries (expected differences: introduced places count only with evidence, Host ranges come from WCVP, Galls gain observed places); 100% Fact–Source coverage; Jeff's judgement that old and new look similar, with much better data; trial metrics (agreement with the database, error attribution, quote verification rate, cost per Source).

## Child plans

| # | Plan | Starts after | Finished needs | Status | Doc |
|---|---|---|---|---|---|
| 0 | House in order: the [cleanup plan](../cleanup/README.md), including the architecture baseline | | | Done (2026-11-27) | [cleanup](../cleanup/README.md) |
| 1 | Regroup the old tracker's phases into children 2–15, and order them | 0 | 0 | Done (2026-11-27); its content now lives in this table and the child docs | |
| 2 | Design and the UI | 1 | its decisions, each before the work it shapes | In progress: the editing decision, brief with Jeff | [design-and-ui](design-and-ui.md) |
| 3 | Collecting Source documents | 1 | 1 | Can start | [source-documents](source-documents.md) |
| 4 | Review cleanup | 2 editing | 2 editing | Not started | [review-cleanup](review-cleanup.md) |
| 5 | One write path and editor | 2 editing (the writer inventory alongside 4) | writers: 4, 2 audit, 2 plants; editor: writers, 2 UI, 2 taxonomy | Not started | [write-path-and-editor](write-path-and-editor.md) |
| 6 | Ranges | 2 ranges, 5 writers | 2 ranges, 5 writers | Not started | [ranges](ranges.md) |
| 7 | Migration and legacy data | 1 (the data cases) | 5 writers, 6, 2 plants, 2 notes | Can start: the data cases | [migration](migration.md) |
| 8 | Gallformers notes | 2 notes | 2 notes, 5 writers | Not started | [notes](notes.md) |
| 9 | Gall relationships | 5 writers | 5 editor, 7's inquiline audit | Not started | [relationships](relationships.md) |
| 10 | Public site and API | 1 (the public bugs and wording) | 6, 9, 2 public | Can start: the public bugs and wording | [public-site](public-site.md) |
| 11 | Import at scale | 1 (golden rebuild, long-Source research, profiling) | 3, 5 writers, 2 vocabulary | Can start: golden rebuild, long-Source research, profiling | [import-at-scale](import-at-scale.md) |
| 12 | Preview and replay | 1 (provisioning, backups, photos, deployment files) | 7, 11 | Can start: provisioning, backups, photos, deployment files | [preview](preview.md) |
| 13 | Process Sources and notes on preview | 12 | 5 editor, 8, 12, 2 overview | Not started | [process-on-preview](process-on-preview.md) |
| 14 | Rehearse and cut over | 12 (the runbook earlier) | 10, 13 | Not started | [cutover](cutover.md) |
| 15 | After release | 14; production stable | 14; production stable | Not started | [after-release](after-release.md) |

Numbers name the children; they are not a queue. Each child's doc says when it is finished and holds its backlog until it is planned; it gets its detail when it is next on its track. **Starts after** is what a child's first piece of work needs; **Finished needs** is what its completion needs. Two children carry named checkpoints that other rows cite, so nothing waits on more than it uses:

- **2's decisions** each land before the work they shape (the next table); 2 as a whole gates nothing.
- **5 writers**: the writer inventory done, every Fact write packaged, packages atomic, Gallformers statements timestamped, evidence preserved, replay mechanical. **5 editor**: the agreed screens connected to those writers, duplicate editing surfaces retired, merges walked, inspector latency fixed, the connected-system audit passed. Taxonomy acts follow 2's taxonomy decision within the editor checkpoint, so the other writers don't wait for that design session.

2's decisions and the work each is settled before (each links to its backlog in [design-and-ui](design-and-ui.md)):

| Decision | Settled before |
|---|---|
| [Editing](design-and-ui.md#editing): the editing approach, Undo scope, the three [curation rules awaiting Jeff](design-and-ui.md#curation-rules), and reconciling taxon creation at a name decision with all-or-nothing packages | 4 |
| [Audit](design-and-ui.md#audit): the layer's completeness, including when Source records are tracked | 5 writers |
| Plants: whether the curator gate applies to POWO/WCVP statements, and how a database Source's releases are dated | 5 writers, 7 |
| [UI](design-and-ui.md#ui): the screen accounting, interfaces and stubs, photo attribution, and Jeff having used the screens | 5 editor |
| [Taxonomy](design-and-ui.md#taxonomy): the taxonomy API session and the ten [taxonomy rules awaiting Jeff](design-and-ui.md#taxonomy-rules) | 5 editor |
| [Ranges](design-and-ui.md#ranges): the screens and curation | 6 |
| [Notes](design-and-ui.md#notes): the categories, dating and judgement notes; the dating also settles the undescribed-Gall confirmation step and its replay hazard | 7, 8 |
| [Vocabulary](design-and-ui.md#vocabulary): curation at scale and the import reliability criteria | 11 |
| [Public](design-and-ui.md#public): the public Source list | 10 |
| [Overview](design-and-ui.md#overview): its shape agreed in 2, finished against the actual workflow | 13 |

```mermaid
flowchart LR
  D2["2 decisions and UI"] -.-> C4 & W5 & E5 & C6 & C8 & C11 & C10
  C4["4 Review cleanup"] --> W5["5 writers"] --> E5["5 editor"]
  W5 --> C6["6 Ranges"] --> C7["7 Migration"] --> C12["12 Preview and replay"] --> C13["13 Process on preview"] --> C14["14 Cut over"] --> C15["15 After release"]
  C3["3 Documents"] --> C11["11 Import at scale"] --> C12
  W5 --> C8["8 Notes"] --> C13
  W5 --> C11
  W5 --> C9["9 Relationships"]
  E5 --> C9 --> C10["10 Public site"] --> C14
  C7 -. "inquiline audit" .-> C9
  C6 --> C10
  E5 --> C13
```

**Parallel tracks** (Jeff, 2026-11-27): the children run in parallel sessions around one spine, 2 editing → 4 → 5 writers → 6 → 7 → 12 → 13 → 14, each session still one piece of work. Everything else runs alongside it:

- **From now:** 3 on production; 7's data cases with Jeff; 10's public bugs and wording; 11's golden rebuild, long-Source research and profiling; 12's provisioning, backups, photo isolation and deployment files; 2's decisions and screen accounting.
- **Once 5 writers is reached:** 6, 8, 9 and 11's writer work in parallel, while 5 continues to its editor checkpoint.
- **Late joins:** 10 finishes after 6 and 9; 13 needs 5 editor (curators work through it), 8 and 12.

The tracks share one branch, so two tracks never change the same code at once: work off 5 builds on its writers rather than reshaping them, and a change to a writer goes back through 5. Jeff's time (decisions, walks, sign-offs) is the real limit on how many tracks run together; the decision table shows which of his decisions unblocks what. The first replay rehearsal is a gate before any real preview curation, not something left until cutover.

Planning each child plan or phase starts by reading the [backlog](../backlog.md) for entries it should take in (Jeff, 2026-11-26), and its own doc's backlog.

Of the cross-cutting decisions, four are settled (below), the notes analysis is in review, and three are open (ranges' screens and curation, the taxonomy API, dating the notes' Facts); their backlog is in [Design and the UI](design-and-ui.md).

## Build approach

A new back-end, built whole on `taxogall`, replaces the old one in place, with no facade and no dual-write. The back-end changes so much that it is a rewrite, about 80% of today's UI is admin, which the new model replaces anyway, and the public 20% changes little. Old and new never run side by side: there is one rehearsed cutover.

- **New:** the domain core (Galls, taxa, Sources and Facts, import, read models, audit), and ranges and places on PostGIS. **Reused as it is:** auth and users, Oban, S3 storage and images, search infrastructure, maintenance mode and deploy.
- **The UI first** (Jeff, 2026-11-14): the whole UI is accounted for against what Gallformers needs, and what's missing is built early against the back-end interfaces, stubbed where they don't exist yet. Jeff judges the plan's completeness by using the screens.
- **Branch drift:** merge `main` into `taxogall` regularly; production hotfixes land on `main` and flow over.
- **Rejected:** building alongside the old system (a separate Postgres schema, duplicate public pages behind a route flip, or empty tables shipped dark to `main`), which doubles every public page and puts schema churn into production migrations.

## Settled decisions (do not reopen)

The domain's language and its settled rules are in [domain-model.md](../domain/domain-model.md) and aren't repeated here: Galls and their names, taxonomy and the curator gate, plants, taxonomic acts, Sources and Facts (newer work wins, standings, attribution, the two Gallformers Sources, what is a Fact and what is editorial), ranges, Traits and generations, and Relationships. The system as built is in [the architecture docs](../architecture/README.md). This section holds what the work needs beyond them.

**One write path** (Jeff, 2026-11-12; [decision](../architecture/decisions.md#2026-11-12-one-write-path) and rule S5, not yet built in full):

- For any data, exactly two ways in: one editing screen in the UI, and the import. Both call the same code to validate, write and read it.
- A curator's edit is an ingestion: a small package under the Gallformers Source, through the same code path and rules as a paper's import. Edits collect in the curator's change set and apply when the curator applies it (`Gallformers.Curation`).
- Manual editing is either correcting how an accepted Source was read, under that Source's authority and at its date, or a change under Gallformers' authority. A Gallformers curator can do anything under the Gallformers Source, including changing a Gall's Inducer, generation and descriptions, creating a Gall, and setting a range to "only here".
- Replay is mechanical: every write goes through its one path, so replay re-applies the same writes in order, with no per-kind replay code.

**Built, and described in the architecture docs** rather than here: the audit layer, the two systems and their isolation, synchronous change events, the ID sequence and crosswalk, a Fact's identity, and the taxon tree kept in step with the accepted Facts ([decisions](../architecture/decisions.md), [rules](../architecture/rules.md) S4 and S6, [Data](../architecture/README.md#data)). Today's taxonomy tree comes in as Gallformers legacy data.

**Dropped** (Jeff, 2026-11-16): the data-complete flags, a Gall's lead Source, and curator notes on Facts and taxa. What is a Fact and what is editorial is in the domain doc.

**Ranges** (Jeff, 2026-11-16) are in the domain doc. Places get PostGIS boundaries.

**The old site's data** (Jeff, 2026-11-12 and 11-15):

- All of it comes over as Gallformers legacy data: its Facts as packages through the same import path as any paper; what isn't a Fact (Gall skeletons, plants and their ranges, Source records, keys) copied directly, each kind through its one writer. The curated places in a Host's introduced range become legacy occurrence Facts (Jeff, 2026-11-16). The old season tags are dropped.
- The old notes are sorted by deterministic, repeatable code, never imported blindly. Undescribed-Gall notes are processed as Sources; pure ID notes become the Gall's ID Notes field, attached to no Source.

**The existing Sources** (Jeff, 2026-11-17): reprocess the scans, open, paywalled and website Sources (websites one cited page at a time), with a lookup pass for links that aren't the document; Gagné 2026 instead of 1989; Russo 2021 from an author PDF, with its excerpts as fallback; other copyright books stay as Sources with legacy citations until a manual-entry UI after release; drop the uncited Sources but one kept for its photos; merge the duplicates; replace the Sci-Hub links; keep excerpts, hidden per Gall once its package is approved; photos keep their credit.

**Getting a Source in** (Jeff, 2026-11-17 to 11-21; [decision](../architecture/decisions.md#2026-11-22-get-sources-in-through-a-shared-private-bucket-with-conversion-on-a-sprite-and-the-llm-stages-on-curators-machines)): curators collect, verify and convert documents on today's production site, so other curators can help now; conversion runs on a Fly Sprite. Jeff and Adam run the LLM stages locally on their own subscriptions against preview. Each stage writes once to the Source's folder in the shared private bucket, through signed URLs. The import contract is in `priv/import/` and [the producer guide's background](../import/producer-guide-background.md); the procedure is [source-intake.md](../../runbooks/source-intake.md).

**The old public API** (Jeff, 2026-11-16; [decision](../architecture/decisions.md#2026-11-16-keep-the-public-api-released-as-apiv3)): it has real users, so it's kept and released as `/api/v3` (3.0.0), with `/api/v2` returning 410 at release.

**Cutover** (Jeff, 2026-11-12; [decision](../architecture/decisions.md#2026-11-12-build-real-data-on-preview-and-replay-it-onto-production-at-cutover)): real data is built on preview, then in production, never on a developer's machine. Sources are processed into a migrated production copy on preview. At cutover, production is migrated fresh and preview's work replayed onto it, so the live site stays editable meanwhile. Replay is rehearsed early onto a separate database, and the cutover until boring. Merging `taxogall` into `main` deploys at once, so the runbook guards against an accidental merge or deploy. The old tables stay until then, because the migration reads them.

**Scale isn't a risk:** about 10⁶ rows of Facts and attributions, with a generous ceiling of 10⁷.

## Open design work

Each is settled before the work that depends on it; the decision table under [Child plans](#child-plans) says which, and [Design and the UI](design-and-ui.md) holds their backlog.

- The full UI accounting ([design-and-ui](design-and-ui.md#ui)).
- A Gallformers overview: how it works, for curators, developers and agents, and how it differs from the old site. Input, from the 2026-09-30 discovery interview (confirmed by Jeff, 2026-11-27): academics want to trust the data, get new findings in and search deeply ("do we have a gall matching this barcode?", "what facts come from Weld 1956?"); curators want to maintain data without a tedious, error-prone manual process; casual users (identifying a gall, following a link) already have what they need, so don't make it worse.
- Ranges: the screens and curation ([design-and-ui](design-and-ui.md#ranges)).
- The taxonomy API, in its own design session, learning from prior art such as iNaturalist's swaps, splits and merges (Jeff, 2026-11-15). What iNaturalist's code shows (the 2026-10-02 taxonomy migration research, folded in cleanup step 9): a split is automated when every daughter has an atlas (its known places), each record going to the daughter whose places it falls in, otherwise to their common ancestor; changes under vascular plants (Tracheophyta) need approval; taxon framework relationships (match, one_to_one, many_to_one, one_to_many, many_to_many, alternate_position, not_external, not_internal) record where iNaturalist departs from an outside authority such as POWO. A plant split or lump reaches every Gall on that plant (Adam, 2026-02-22, in his interview on merges and splits): a split needs triage, fanning the Galls out to every daughter (marked unverified), substituting one default successor, or assigning them per Gall; a lump lists the affected Galls for review rather than repointing them silently. It reviews the ten taxonomy rules already built on `taxogall`, which wait for Jeff (Jeff, 2026-11-27, cleanup step 8), each with its context, alternative and code in [design-and-ui](design-and-ui.md#taxonomy-rules):
  - a split question suggests a daughter from shared Hosts, as a suggestion, never bulk-accepted.
  - a split may keep A among its daughters, in its narrow sense.
  - a retracted split or lump leaves moved Galls where they are; moving them back is curator work.
  - lumping B into A declines real Sources' statements about B ("B was merged into A"), kept as history.
  - a revalidated name keeps outranking the old synonymy even after a later rename (the agent's reading, for Jeff to confirm; the alternative is a one-line change).
  - taxa an import creates have their name and placement accepted as created.
  - a Gallformers taxonomy batch moves the tree without acceptance.
  - a paper agreeing with the tree raises no question but stays "awaiting".
  - a non-plant's first common name raises a taxonomy question.
  - the cutover carry-over records no curator on its acceptances.
- One shared understanding of how editing works (Jeff, 2026-11-15: probably not every edit through the Fact inspector). It reviews the three curation rules already built, which wait for Jeff (Jeff, 2026-11-27), each with its context, alternative and code in [design-and-ui](design-and-ui.md#curation-rules):
  - Undo refuses decisions made before decisions recorded their tree edits, accepted splits, lumps, and Trait-term decisions that changed the vocabulary.
  - any admin can undo anyone's decision.
  - a correction to a taxonomic statement awaits a curator unless "Accept it now" is ticked.
- The Gallformers notes: the categories (the 2026-11-22 analysis, in review) and how to date the Facts from undescribed-Gall notes; and whether the ~200 described-Gall notes that need judgement (synonymy, rulings, hedges) go to an LLM in chunks of 50–100 (about $60–90 for all, a $6–10 trial chunk first, and a change to the note package) or to a curator queue ([design-and-ui](design-and-ui.md#notes)).
- Audit: confirm the layer is complete. The Source records and Host ranges aren't tracked today ([design-and-ui](design-and-ui.md#audit)).
- Plants: whether the curator gate applies to POWO/WCVP statements, and how a database Source's releases are dated.
- Vocabulary curation at scale (Jeff, 2026-11-15 and 11-27; [design-and-ui](design-and-ui.md#vocabulary)): Jeff and Adam adjudicating every Trait term becomes a logjam as Sources queue up, and impossible once non-English Sources are processed. Settled before Import at scale and processing Sources on preview.

## After release, and out of scope

After release: drop the old `species`-centric tables and the `species_id` columns on `image` and `host_range`, and track the Source records in the audit layer; delete the old-model domain docs (`general.md`, `admin-domain-reference.md`; Jeff, 2026-11-27: the domain doc replaces them) and update the runbooks that assume the old tables; review records left with no Facts for removal, old genus-level Hosts included; a manual-entry UI for copyright books; search and the API over Source terms; the PDF page view.

Outside this plan: plant taxonomy as a field of work, Relationships not tied to a Gall, owning Observations, a phylogeny view. Follow-on ideas (phenology, data completeness, notifications, Darwin Core/GBIF/Wikidata, DNA barcodes, deeper iNat integration, GallOnt traits, a host-family filter, a mobile-first ID tool) go in the [backlog](../backlog.md) when they're live.

## Other docs

- [Domain model](../domain/domain-model.md): the domain language.
- [What we told curators, 2026-11-17](../presentations/2026-11-reboot-summary.md).
- [Architecture](../architecture/README.md): the system as built on `taxogall`, with its [rules](../architecture/rules.md), [decisions](../architecture/decisions.md) and [reviews](../architecture/reviews.md).
- [Cleanup](../cleanup/README.md): getting planning, docs and branches in order first.
- [Backlog](../backlog.md): work that belongs to no plan.
