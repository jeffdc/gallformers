# Revisit the phases

Step 1 of [Taxogall](README.md). **Status: done.** Jeff agreed the regrouping and order, and chose to run the children in parallel sessions (Jeff, 2026-11-27: "looks good, we will try parallel sessions").

The recommendation is fourteen child plans in place of mull's eighteen: combine *Decisions first* with *The UI*, *One write path* with *One editor*, and the two migration phases; distribute *Housekeeping* to the work it belongs to. Keep the notes and Gall relationships distinct. No release requirement is proposed for removal. The children run as parallel tracks around one back-end spine, each waiting only on the decisions and checkpoints it uses.

This pass reads all eighteen phase records and their docs, their 192 items (165 committed, 16 captured, five done, five dropped, one in review), the [backlog](../backlog.md), the completed [cleanup](../cleanup/README.md), and the current domain and architecture docs. Mull's `committed` means planned, not implemented. Code checks below are at `ea80d059`; old counts and performance measurements are leads to recheck, not today's measurements.

**Deletes:** no code or historical records in this step. On agreement, the old phase organisation is replaced by the child-plan table below. **Calls:** none; this is planning from repository files and read-only git history.

## Each old phase has a destination

An ID here is a historical reference: `git show mull:phases/<id>.md`, `git show mull:docs/phases/<id>.md`. For its items, use `git grep -El '^phase: "?<id>"?$' mull -- items/` and read the returned files with `git show`. The optional quotes matter: the original lookup misses 38 items, including all of *One editor*, *Import at scale* and *After release*.

| Mull phase | Proposed disposition | What carries forward |
|---|---|---|
| Decisions first (`de5a`) | Regroup into 2 | Keep settled decisions closed. Settle taxonomy, editing/Undo, range curation, note categories and dates, and vocabulary curation before their builds. The notes analysis remains in review. |
| The UI (`08c1`) | Regroup into 2 | Account for every public and curator screen, agree the editing approach, then build missing screens on existing interfaces or explicitly marked stubs. Jeff uses them before 5 connects them to the writers. |
| Collecting Source documents (`ec10`) | Keep as 3 | Collection on production, verification, deterministic conversion on a Sprite, prefetching and the shared private bucket. This remains the agreed exception to building only on `taxogall`. |
| Review cleanup (`db43`) | Keep as 4 | One name-decision path and search, creation/Undo/replay together, one question card, final-step Fact edits, older-answer Undo, keyboard, performance and real-data walks. |
| One write path (`9a53`) | Regroup into 5 | Inventory the writers, package every Fact write, make a package atomic, timestamp Gallformers statements, preserve evidence, finish the audit design and make replay mechanical. |
| One editor (`64e1`) | Regroup into 5 | Connect the agreed screens to those writers, retire duplicate editing surfaces, finish and walk merges, fix inspector latency and observation import, then audit the connected system. This remains a distinct checkpoint within the child plan. |
| Ranges (`375b`) | Keep as 6 | PostGIS places, Host ranges as Facts, potential and observed ranges, occurrence coordinates, restrictions and conflicts, one range editor, matching and explanations in the ID tool and place pages. |
| Migration data (`d51b`) | Regroup into 7 | Revisit curated decisions with Jeff, fix old data reproducibly, preserve aliases, resolve plant duplicates and misapplied names, handle Source records, and run strict on a current copy. |
| Migration through the import (`a627`) | Regroup into 7 | Build legacy packages using the shared import, compare field by field, preserve IDs and editorial records, exclude base packages from replay, and measure the full migration. Data decisions and conversion code have one owner. |
| Gallformers notes (`e090`) | Keep as 8 | Implement the agreed classification and dating, preserve pure ID notes as editorial content, prepare the Fact packages and handle unmatched Hosts and judgement notes. Apply the real notes on preview in 13. |
| Gall relationships (`63c6`) | Keep as 9 | All fifteen kinds and qualifiers, both directions, the community on Gall and organism pages, modified forms, alternate-generation proposals and mismatch checks. Extraction quality is also checked in 11. |
| Public site, settled (`c3bd`) | Keep as 10 | ID/search behaviour, public taxon and Source pages, iNat IDs, API v3/v2 retirement, the public snapshot, public bugs, wording and release notes. Range behaviour belongs to 6. |
| Import at scale (`81e9`) | Keep as 11 | Large-package measurements and batching, reliable long-Source reading, golden answers, validator agreement, cost/model reporting, vocabulary and the local producer's stages. Own the producer-facing run API here too, formerly in Preview. |
| Preview environment (`f709`) | Keep as 12 | Persistent Postgres/WCVP, backups and restore, isolated photos, current deployment files/runbook, the deployed run API, stable Source IDs and the first replay rehearsal on a separate database. |
| Process Sources on preview (`c887`) | Keep as 13 | Trials, the agreed vocabulary preparation, curator onboarding, all required Sources and notes processed and reviewed, coverage and reliability measured. Real curation lives here. |
| Rehearse and cut over (`9a05`) | Keep as 14 | A real edit freeze, deploy protection, rehearsed migration/replay/rollback, old links and bookmarks, release gates, Jeff's comparison, cutover and verification. |
| After release (`2e83`) | Keep as 15 | Retire old tables only once stable, replace the old-seed dependency first, remove old-model docs, audit images, review unsupported records, and the already deferred work. |
| Housekeeping (`726a`) | Drop as a separate phase | Cleanup has finished the architecture/docs/rules/branch work. The remaining work goes to named owners below; it is not declared done or discarded. |

## Proposed order

These are the README's rows. Numbers name the children; they are not a queue. The work runs as parallel tracks around one back-end spine, each track a sequence of single-session pieces. Each child gets its detailed doc only when it is next on its track.

**Starts after** is what a child's first piece of work needs; **Finished needs** is what its completion needs. Two children carry named checkpoints that other rows cite, so nothing waits on more than it uses:

- **2's decisions** each land before the work they shape (the next table); 2 as a whole gates nothing.
- **5 writers**: the writer inventory done, every Fact write packaged, packages atomic, Gallformers statements timestamped, evidence preserved, replay mechanical. **5 editor**: the agreed screens connected to those writers, duplicate editing surfaces retired, merges walked, inspector latency fixed, the connected-system audit passed. Taxonomy acts follow 2's taxonomy decision within the editor checkpoint, so the other writers don't wait for that design session.

| # | Child plan | Starts after | Finished needs | Finished when |
|---|---|---|---|---|
| 2 | Design and the UI | 1 | its decisions, as below | The open cross-cutting decisions are recorded, every needed screen is accounted for, and Jeff has used the missing/changed screens with stubs clearly marked. The overview and curator guide have an agreed shape. |
| 3 | Collecting Source documents | 1 | 1 | Curators can collect, verify and convert documents on production; the conversion is repeatable, bad conversions stop, and the shared bucket is ready. Its first piece is the deploy protection (b6e0 and the backlog's cache-poisoning fix). |
| 4 | Review cleanup | 2 editing | 2 editing | One coherent review, with its old pages removed, working Undo and keyboard, and the real-data walks completed. |
| 5 | One write path and editor | 2 editing (the writer inventory alongside 4) | writers: 4, 2 audit, 2 plants; editor: writers, 2 UI, 2 taxonomy | The agreed screens, import, migration and replay use the same writers; packages are atomic; the merge workflow and connected-system audit pass. |
| 6 | Ranges | 2 ranges, 5 writers | 2 ranges, 5 writers | Stored data, maps, editing, ID matching and place pages implement the domain's range rules. |
| 7 | Migration and legacy data | 1 (the data cases, starting with 29b2 and the inquiline audit 98a7) | 5 writers, 6, 2 plants, 2 notes | Curated decisions are reviewed, legacy Facts use the import, comparisons pass, and a strict migration on a current production copy is timed. |
| 8 | Gallformers notes | 2 notes (the sorting code, 1925) | 2 notes, 5 writers | The classification, editorial move and package preparation are tested against the agreed categories and dates; the real notes are ready for preview processing in 13. |
| 9 | Gall relationships | 5 writers | 5 editor, 7's inquiline audit (98a7) | Communities and alternate generations work through the shared readers and writers, including the modified-form cases that audit finds. |
| 10 | Public site and API | 1 (the public bugs and wording) | 6, 9, 2 public | Public behaviour is documented and verified, iNat mappings and their mismatch queue are handled, v3 and the snapshot are ready, and visible changes are documented. |
| 11 | Import at scale | 1 (golden rebuild, long-Source research, profiling) | 3, 5 writers, 2 vocabulary | The producer and run API implement the agreed intake design; speed, completeness, quote accuracy and cost have been measured, and vocabulary curation is workable. |
| 12 | Preview and replay | 1 (Postgres and WCVP, backups, photos, deployment files) | 7, 11 | Preview is persistent and backed up, producer delivery works there, and migration plus replay has passed on a separate database. |
| 13 | Process Sources and notes on preview | 12 | 5 editor, 8, 12, 2 overview | Trials pass, curators can work independently, every required Source and note is dealt with, and coverage and reliability are known. |
| 14 | Rehearse and cut over | 12 (the runbook earlier) | 10, 13 | The full rehearsal and rollback pass, every release gate passes, and production is cut over and verified. |
| 15 | After release | 14; production stable | 14; production stable | The old system's remaining storage/code/docs are retired safely, and the deferred cleanup is handled. |

2's decisions and the work each is settled before:

| Decision | Settled before |
|---|---|
| **Editing**: the editing approach (cf5a), Undo scope (0999), the curation rules (677c, 7857, dd01), and reconciling taxon creation at a name decision with all-or-nothing packages | 4 |
| **Audit**: the layer's completeness, including when Source records are tracked (c350) | 5 writers |
| **Plants**: whether the curator gate applies to POWO/WCVP statements, and how a database Source's releases are dated | 5 writers, 7 |
| **UI**: the screen accounting (a4de), interfaces and stubs (2e6f), photo attribution, and Jeff having used the screens | 5 editor |
| **Taxonomy**: the taxonomy API session (de26) and the ten rules awaiting Jeff | 5 editor |
| **Ranges**: the screens and curation (7128) | 6 |
| **Notes**: the categories (5352), dating (76f1) and judgement notes (2ac6); the dating also settles 15ca and 5248 | 7, 8 |
| **Vocabulary**: curation at scale (542d, 1878) and the import reliability criteria (eca1) | 11 |
| **Public**: the public Source list (7872) | 10 |
| **Overview**: its shape agreed in 2 (e147), finished against the actual workflow | 13 |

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
  C7 -. "98a7 audit" .-> C9
  C6 --> C10
  E5 --> C13
```

The spine is 2 editing → 4 → 5 writers → 6 → 7 → 12 → 13 → 14. It is inherent: mull had the same chain (*Review cleanup* before *One write path*, *Ranges* before *Migration through the import*, both before preview processing and cutover). Everything else runs alongside it:

- **From now:** 3 on production; 7's data cases with Jeff; 10's public bugs and wording; 11's golden rebuild, long-Source research and profiling; 12's provisioning, backups, photo isolation and deployment files; 2's decisions and screen accounting.
- **Once 5 writers is reached:** 6, 8, 9 and 11's writer work in parallel, while 5 continues to its editor checkpoint.
- **Late joins:** 10 finishes after 6 and 9; 13 needs 5 editor (curators work through it), 8 and 12.

The tracks share one branch, so two tracks never change the same code at once: work off 5 builds on its writers rather than reshaping them, and a change to a writer goes back through 5. Jeff's time (decisions, walks, sign-offs) is the real limit on how many tracks run together; the decision table shows which of his decisions unblocks what. The first replay rehearsal is still a gate before any real preview curation, not something left until cutover.

## What must survive the regrouping

- **Design (2):** the README's [open design work](README.md#open-design-work) is the decision list, including the ten taxonomy and three curation rules awaiting Jeff. Add the UI's Undo scope (0999), photo-attribution behaviour and unconfirmed editing choices from `08c1`; the public Source-list question (7872); and import reliability criteria (eca1). The overview includes the curator-guide rewrite (cleanup step 10, e147, af84), and is finished against the actual workflow before 13. These decisions are not made by this revisit.
- **Review (4):** keep the full A–J audit in `mull:docs/phases/db43.md` as input, including the Fact inspector's shared searches and photo picker, test fixtures/async teardown, honest counts and reading-fix consistency. Keep the inaccessible queue (3a71), list/progress problems (43a6), stuck rename proposal (d0e6), Trait/grouped-reading limits (ecfd) and inconsistent option cards (ba1e). The all-scenario demo (85fa) stays deferred for reconsideration around cutover; the wider “Add a statement…” (e2a4) waits for evidence from real Sources.
- **Writers/editor (5):** carry the merge walk (5c26) and Adam's requirement that merging either way loses no data; reading fixes beyond Hosts (0183); inspector latency (7bab); context-aware palette editing (7e44); blocking an observation that names the wrong species (b3ea), with the Gallformers-code rule for undescribed Galls (c6f6); shared change wording (b8d9); and the unexplained audit conflict (0162). Include the architecture backlog's context-owner violations as the affected writers are reworked, and its changeset audit as investigation before changing them. Keep all editorial data in the writer inventory, including images, content and users.
- **Ranges (6):** take in the backlog's ID/map/place discrepancy, the introduced-region decision error (233e), no-range gaps (2ca4) and the writers' prevention of new gaps (6141). Replace the old active range implementation, but preserve the legacy inputs and parity comparison until their agreed retirement; do not drop the old tables early.
- **Migration (7):** all `d51b` data cases remain, including the lost aliases (0dac), unknown/Cynipini Inducers (abfe, 845f), one-word plants (a7cd), plant merges and sensu (7373, f504), common names (8251), unconfirmed agent calls (e8ed), the broader scan (6d21), and the lookalikes article Jeff or Adam writes (3a7a). Apply the settled Source fates by explicit reviewed records, retaining photo credits and excerpts. Drop legacy season tags. The dates chosen in 2 settle the undescribed-Gall confirmation step (15ca) and replay hazard (5248).
- **Notes (8, then 13):** retain the analysis 5352, categories 70ec, dating 76f1, judgement-notes choice 2ac6 and unmatched/changed Hosts f6a7. Do not revive the dropped “date everything about now” plan (a6a3), or run each note through an LLM separately.
- **Relationships (9):** retain the inquiline/modified-form audit (98a7, 5d3a), reverse organism view, all qualifiers and derived hyperparasitism (cbba), extraction check (91e9), generation edge cases (a828) and reviewed pair proposals (e143). Public species pages already exist; inspect their associate coverage rather than rebuilding them (0a4f).
- **Public site (10):** keep all `c3bd` findings: unsupported/retracted Source Facts, rank routes and aliases, Host ancestry and deep links, canonical markup, palette search and navigation, dark maps/error pages, Jeff's home wording and gallformer-group wording. Keep iNat matching (4a30) and Adam's queue for mappings broken by a merge/split. The snapshot decision includes pending Trait terms' private IDs/evidence (d054, formerly d641). The API's range shape comes from 2/6; do not copy the obsolete “empty means anywhere” release note.
- **Documents (3) and import (11):** conversion quality and machine-independent OCR belong to 3 (2a19, 3ee2), with Latin OCR (476a) considered there. 11 keeps the golden rebuild, v5 regressions, shared validation, positive guide wording, long-Source experiment, batching before incremental recomputation, engine-reported model and total cost. Its backlog inputs are vocabulary curation (542d/1878), alternative engines (3c5c), uncited passages (4233), contradictory common/Latin Host names (5360), form labels (88b4), proposed descriptors (ccd0), the old “new species” match (89fe), and moving succulent to walls (e9d8). Ideas are assessed there, not silently promoted to release requirements. The old website-design item (6b9c) is settled by the later per-page intake decisions; implement those.
- **Preview (12):** absorb the backlog's missing database/tiles configuration, photo-upload CORS check, backup/restore work and protection against destroying unexported curation. Move the run API's code to 11, deploy/integration to 12; the obsolete package-upload-page item (06df) is replaced by the agreed run API. Source IDs from 100000 and replaying the logged WCVP authorship (3911) must work before real curation begins.
- **Processing (13):** the ~850 seed terms (45f8) are an input to the vocabulary decision, not a renewed requirement that Jeff and Adam manually adjudicate everything. Preserve trials covering papers, websites, research data, corrections and retractions (df2d); the coverage report (8820); the intake runbook and Adam's walk-through (3f04, af84). Legacy-only Facts remain unconfirmed, not deleted.
- **Cutover (14):** bring the deploy branch guard/cache fix forward before the first deployment work (3); finish the real edit freeze through 5's writers and verify it here (2c68). Keep the storage/private-snapshot gate (1743), old URLs/bookmarks/keys, final Source delta, timing, rollback and Jeff's sign-off. Replace the stale API-v2 smoke check and release-only workflow settings. Keep the parity tool through the final comparison, then retire it (42fd).
- **After release (15):** keep image auditing (23c2), no-Facts review (9e62), manual book entry (7fe5), and old storage/docs retirement (61ef, ccd7). Replace the old-seed dependency before deleting the catalog migration's inputs. The browser-test rebuild stays after cutover as Jeff decided in cleanup; the older pre-cutover rebuild item (978f) does not override that. Release verification still exercises the curator journeys. The test-suite inventory (9c9a) uses today's testing philosophy and hook tests, not the old unresolved framework choice.

## Housekeeping's remaining work

The completed cleanup covers the architecture/CODING_STANDARDS rewrite, agent rules, old design-reference drift, guardrail sharing and the old merge-main task (a28e, 403b, 5d2d, parts of 88ea, ced2). It also deleted the built mockups (bf2a); their existence and deletion gates in the old phases are stale. There is no need to recreate or re-retire them. Regular merges from main continue as the README already requires.

The remaining items have owners:

| Work | Destination |
|---|---|
| Multiple-selection typeahead (867f), component flash dismissal (6c40), keyboard-operable uploads (a5ba) | 2 accounts for them; 5 finishes the shared editing components. Preserve the catalog's typeahead behaviour. |
| Dev compile and local/CI check parity (1156, 3018), the truthy assertion/check enforcement (d0e1), known test races (9d1b) | The backlog's check gaps, picked up before the next code build that relies on them; never waive a failing check. The new prod-compile backlog entry belongs with these. |
| Working converted dev setup (35f6), durable dev package storage outside a checkout (cce1) | 5's implementation setup; the README doc pass alone did not prove the setup works. |
| Untested deletion/preview fixes (e026), dropped-table entry in Undo (e503) | 4, where these paths and their tests are reworked. |
| Manual deploy from a non-main branch (b6e0) | 3's first piece, the deployment protection; verified again in 14. Include the backlog's cache-poisoning fix. |
| The checks-only taxogall-to-main PR (4a47) | Keep the requirement for green GitHub checks; reconcile the old PR mechanism with today's CI in the check-gap work. No early merge to main. |
| Laptop/database/file leftovers (aa52), remaining comment drift (88ea) | Existing backlog cleanup entries; re-inventory before deleting anything. The old profiling database is considered after 11's measurements. |
| Gallformers overview (e147) | 2, completed for curator onboarding in 13. |

The general backlog remains outside this plan unless the corresponding child takes an entry in: Auth0 replacement, dependency upgrades/heartwood UI, unrelated production fixes, analytics and follow-on features are not new Taxogall release gates. Backlog entries keep their text and old phase labels; the mapping above gives their destinations, and each child takes its entries in when it is planned.

## Conflicts to keep visible

- Current domain rules supersede the old phase text that calls plants/ranges editorial, treats all introduced Host places as potential range, gives no-range Galls an everywhere match, merges the two Gallformers Sources, or keeps the dropped fields. The current change tray remains the starting point; “apply immediately” is not permission to bypass it.
- The older requirement to create taxa at a name decision and the package's all-or-nothing requirement need reconciling in 2's editing decision, before 4. This pass does not invent a third write path to satisfy both.
- Mull's One write path includes Source-row audit work (c350); the current README puts tracking Source records after release while leaving audit completeness open. Keep that timing visible in the audit design, and prove replay preserves Source changes before preview is used. Moving the audit work across the release boundary needs Jeff's decision.
- The old plan says to rebuild the admin browser suite before release; Jeff moved the rebuild after cutover in cleanup. Its coverage/use-case accounting remains input to 2 and the release verification.

## Next

Plan 2 in its own session, starting with the editing decision, the head of the spine, alongside the screen accounting and a short list of the decisions it exposes. 3 and the other pieces marked "Can start" in [the README](README.md#child-plans) are each planned in their own session when Jeff picks them up. Do not translate the 165 old committed items into another advance task list; "What must survive" is the ledger each child reads when it is planned.

Checked 2026-11-27: all eighteen phases mapped once, every Housekeeping item has an owner, every cited ID exists in mull, and the dependencies have no cycles.
