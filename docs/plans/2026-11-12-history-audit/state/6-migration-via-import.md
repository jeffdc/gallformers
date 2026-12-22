# 6. The catalog migration through the import path: feasibility

Read-only study, 2026-11-12, branch `taxogall`, dev database `gallformers_taxogall` (which has had the replay applied on top of the migration: 45 packages, 414 queue items). Counts are from that database; "legacy" means the "Gallformers legacy data" Source (id 933, kind `database`, undated), "Gallformers" the Gallformers Source (id 58, "Gallformers ID Notes", kind `gallformers`).

## The short answer

Feasible, and less of a rewrite than it sounds. The migration already writes every Fact through the importer's own writers: `LegacyFacts` calls `Catalog.assert_fact/4` (legacy_facts.ex:288) and `LegacyTaxonomy` calls `Taxa.assert_act/4` (legacy_taxonomy.ex:146), which are exactly what `ApplyGall` and `ApplyTaxonomy` call through `Import.Diff` (apply_gall.ex:218-225, apply_taxonomy.ex:77-84). What the migration skips is the layer above them: the contract, the validator, name and Gall resolution, the diff, batch statements, the queue and the replay log. So "through the import path" means wrapping the plans the migration already computes into packages, not re-deriving the data.

About 95% of the Facts can be said in today's contract (most cleanly as the legacy Source, which today can only be addressed as a "reading fix"); the rest need four small contract additions. Gall and taxon records (ids, names, plants, ranges, images, citations, notes) are not Facts and stay a direct copy, and most already go through one shared writer. The real work is: a proper way to address the undated base in a package, chunking (one big package cannot work), keeping base packages out of the replay log, and a field-level comparison harness.

## 1. Inventory of what the migration writes

Buckets: **A** expressible today as a package; **B** expressible with a named contract or apply addition; **C** not a Fact, stays a direct copy (with whether one shared writer exists).

### Facts and attributions (about 65,800 of the 66,837 attributions on dev)

| Data (module) | Rows on dev | Bucket | Evidence and what's missing |
|---|---|---|---|
| Inducer Facts, legacy (`LegacyFacts.inducers`, legacy_facts.ex:179-197) | 3,691 attributions (`inducer_of`) | A (as legacy Source) / B (as a proper base) | `relationship_fact` type `inducer_of` (gall.schema.json `relationship_fact`), applied by `ApplyGall.key_and_extra` → `relationship(:taxon_to_gall)` (apply_gall.ex:482, 541). Undated today only via `source.reading_of` = legacy Source with empty evidence (checks.ex:134; attributions.ex:102 gives no `stated` for a non-Gallformers Source). Adds `attribution_names` rows the migration does not write (apply_gall.ex:545-550). |
| Host Facts, legacy (`LegacyFacts.hosts`, legacy_facts.ex:201-247) | 8,265 attributions (`host_of`) | A / B as above | Same `relationship_fact`, type `host_of`; Host refs resolve with kingdom Plantae (resolver.ex:233). Genus Hosts (from placeholders) are genus taxa in Plantae, so they resolve. |
| Trait Facts, legacy, nine traits plus detachable (`LegacyFacts.traits`, legacy_facts.ex:258-293) | 31,559 attributions | A / B as above | Format 3 `trait_fact_v3` (`trait`, `value{value, as_written}`); every value in use is in `vocab/traits.json` (checked: 0 of 119 missing). In a reading fix the value is written as given, skipping term placement (apply_gall.ex:143-152, 497-502); the attribution also gets `term` = as_written, which the migration leaves empty. |
| Gall alias Facts, common names, legacy (`Aliases.apply_row`, aliases.ex:325) | ~283 | A / B as above | `alias_fact` (gall.schema.json), apply_gall.ex:527-531. |
| Gall alias Facts, former labels and codes, legacy (aliases.ex:325) | 125 former labels, 0 codes | B | The contract's `alias_fact` has no kind; apply writes a new alias as `common_name` (apply_gall.ex:524-531; alias_fact.ex:45). Needs an optional `alias_kind` (`common_name`/`former_label`/`code`) in the schema and in `key_and_extra`. |
| Range `only` Facts, legacy (`Ranges.assertions`, ranges.ex:492-494) | 0 on dev (decision-driven) | A / B as above | `range_fact` `adjustment: only`, place code; all 4,547 places have codes in `place-codes.schema.json`. |
| Range `exclude` Facts, Gallformers, undated with a statement text (`Ranges.exclusion`, ranges.ex:506-516) | 324 | B | A Gallformers statement must carry `stated_on` (common.schema.json `statement_evidence` requires `text` and `stated_on`); a reading fix of the Gallformers Source with no evidence would be undated but lose the text (attributions.ex:86-90). Needs undated statement evidence for the base. |
| Undescribed Galls' Facts confirmed by Gallformers, dated the run day, with a statement text (`UndescribedGalls.assertions`, undescribed_galls.ex:30-55) | 14,334 (3,324 relationships, 11,010 traits; dated 2026-11-07 on dev) | A | Gallformers batch, `statement` evidence `{text, stated_on}` → `stated`, `statement_text` (attributions.ex:86-99); Gall named by `gallformers_gall_id` (gall_matcher.ex:153, 175). `GallformersFragment.galls_batch/2` (gallformers_fragment.ex:45) already builds multi-Gall Gallformers batches from `Catalog.gall_summary/1`. Traits go through term placement (format 3, value name = term, so "placed"; trait_terms.ex:26-35). |
| Non-plant placements, legacy (`LegacyTaxonomy.plan`, legacy_taxonomy.ex:56-60) | 2,849, of which 91 at the root | A for 2,758 / B for 91 | `placement_act` (taxonomy.schema.json) requires `parent`; a root placement (parent nil) can't be said. Needs `parent` optional (or null) and apply_taxonomy.ex:433-438 to accept it. |
| Non-plant accepted names with rank, authorship, sensu, legacy (legacy_taxonomy.ex:62-72) | 2,849 | A | `name_act` + `taxa[].rank`/`sensu`, authorship as `authorship.as_written` (apply_taxonomy.ex:411-430). All ranks in use are in `ranks.schema.json`. |
| Non-plant synonymies, legacy (legacy_taxonomy.ex:74-77) | 1,910 | A | `synonymy_act`; the synonym is a declared taxon ref (needs a rank: the accepted taxon's) and need not resolve (import.ex:719-731, apply_taxonomy.ex:441-446). |
| Non-plant taxon common names, legacy (legacy_taxonomy.ex:79-85) | 6 | A | `common_name_act`. |

Undated, as far as the code goes: the legacy layer could be written today as reading fixes of Source 933 (`Import.submit_reading_fix/2`, import.ex:2863), which are validated without review and auto-approved (import.ex:2804-2816, 2900-2906), name Galls by id (gall_matcher.ex:176) and allow empty evidence (checks.ex:134). But a reading fix means "Gallformers misread this Source"; every base package would be listed as a fix on the Source page (`ReadingFixes.list/1`, reading_fixes.ex:27). Treat that as a proof that the mechanics exist, not as the design.

### Records that are not Facts

| Data (module) | Rows on dev | Bucket | Single writer? |
|---|---|---|---|
| Higher taxa, added taxa, Inducer species taxa (`Taxa.create_higher`, taxa.ex:290-321; `Galls.create_inducers`, galls.ex:200-222) | 2,849 non-plant taxa (2,315 species), new IDs each run | C | Yes: `Taxa.create_taxon/2` (taxa.ex:114), also used by `ApplyTaxonomy` (apply_taxonomy.ex:233) and `Import.record_plant_added/2` (import.ex:3249). |
| Plants keeping species IDs, with `datacomplete`, `abundance_id` (`Taxa.plant!`, taxa.ex:583-600) | 3,576 | C | Yes, `Taxa.create_taxon/2`. The admin's `record_plant_added` takes no `id`, `datacomplete` or `abundance`, so the migration passes them to the writer directly. |
| Tree rows: names, synonyms, common names, ancestry (via `create_taxon`, `Taxa.place/3`, `Taxa.add_synonym/4`, `Taxa.add_common_name/3`; aliases.ex:291, 308; taxa.ex:321, 494) | 8,734 names (2,309 synonyms), 912 common names, 19,504 ancestry rows | C | Yes, the Taxa writers, which `Taxa.Sync` also uses (sync.ex:383, 427). Plant synonyms and common names are editorial only; the non-plant ones are also stated as legacy Facts above. |
| Crosswalk `legacy_taxon_ids` (`Taxa.add_legacy_id/5`, taxa.ex:626) | 5,463 (1,616 taxonomy, 159 placeholders, 3,688 gall Inducers) | C | Yes. Migration-only data. |
| `host_range` re-keyed by taxon (taxa.ex:716-770) | 1,084,400 | C | No: its own UPDATE SQL. The editorial writer is `Ranges.update_taxon_places/3` (ranges.ex:101), per plant, so it can't be used for a bulk re-key. |
| `taxon_wcvp` from `host_traits` (taxa.ex:785-800) | 2,584 | C | No: its own INSERT SQL, beside the WCVP code in `Ranges.Wcvp`/`TaxonWcvp`. |
| Plants' authorship from WCVP (`WcvpAuthorship.backfill`) | not counted | C | Yes, shared with `Release.backfill_wcvp_authorship/0`. |
| Galls keeping species IDs, with name parts, override, code, generation, abundance, `datacomplete`, default Source (`Galls.create_gall!`, galls.ex:230-252; `GallNames`) | 3,982 (1,551 codes, 914 generations, 1,057 default Sources, 18 overrides) | C | Yes: `Catalog.create_gall/2` (catalog.ex:417), the same writer `ApplyGall` calls (apply_gall.ex:309). |
| Generation groups' taxa (`GenerationGroupTaxa.run`, generation_group_taxa.ex:84) | 7 | C | No: its own `Repo.insert_all`. No other writer exists beyond the listener's merge (taxon_listener.ex:103-110). |
| Legacy citations (`Citations.run` → `Catalog.insert_legacy_citations/2`, citations.ex:37) | 6,679 | C | Yes, though only the migration uses it. Not Facts by design (until the backscan). |
| Gallformers notes as undated note documents (`Sources.store_note/5`, notes.ex:46) | 1,299 | C | Yes, shared with `SourceStep` for note packages (source_step.ex:33-37). |
| Images' typed reference (images.ex:19-41) | 7,549 to Galls, 17 to taxa | C | No: its own UPDATE SQL (re-keying existing rows). |
| Non-gall redirects (`NonGalls.run` → `Catalog.insert_non_gall_redirects/2`, non_galls.ex:104) | 128 | C | Yes. |
| Gall-lookalikes Article (`Articles.create_article/1`, lookalikes_article.ex:28) | 1 | C | Yes. |
| Key couplets re-targeted (keys.ex:82) | 4 keys | C | No: its own UPDATE SQL. |
| Plant merges (`Import.apply_merge_unlogged/2`, plant_merges.ex:92) | 2 rows in the CSV | C | Yes, the editorial merge, run after the Facts exist. |
| The legacy Source itself (`Sources.ensure_source/1`, legacy_facts.ex:137-163) | 1 | C | Yes. |
| ID tool lookup table (`Catalog.rebuild_gall_index/0`) | 3,982 | Derived | Rebuilt from the above. |

## 2. Dating and identity

- **Undated statements.** A Gallformers statement can't be undated: `statement_evidence` requires `stated_on` (common.schema.json), and `Import.Diff`'s "an older Gallformers statement never replaces a newer one" (diff.ex:119-127) relies on dates. The one undated route is a reading fix of a Source that has no date (the legacy Source): empty evidence is allowed only there (checks.ex:134), and a non-Gallformers Source's attribution takes no `stated` (attributions.ex:102). So "the Gallformers Source's undated base" doesn't exist in the contract. Today's base also isn't the Gallformers Source: it's the separate legacy Source, apart from the 324 exclusions. If Jeff wants the database to equal today's, keep the legacy Source and give the base its own Source form, e.g. `"source": {"legacy_data": true}`, or `{"gallformers": true, "undated": true}` for the exclusions. That touches `common.schema.json` `source`, `SourceStep.match` (source_step.ex:91-103), `review_required?` (import.ex:2815-2816), `GallMatcher.curated?` (gall_matcher.ex:175-177), the evidence check (checks.ex:133-137) and `Attributions.statement_attrs` (attributions.ex:86). Moving the base onto the Gallformers Source would change what the database holds (and Gallformers' own taxonomic statements count without acceptance), so it wouldn't be the same database.
- **Galls with their old IDs.** A package can't create a Gall with a given ID: `ApplyGall.create_gall` passes no `id` and derives the name itself (apply_gall.ex:289-309), which isn't the migration's derivation with today's name kept as an override (`GallNames`). A package can, however, name an existing Gall exactly by ID in a Gallformers or reading-fix batch (gall_matcher.ex:153, 175-176). So Galls stay in the skeleton, created by `Catalog.create_gall/2` with their IDs, and base packages point at them. Galls and plants keep their IDs and everything else draws from `entity_id_seq` (catalog_migration.ex:470-490), whichever path writes them.
- **Taxa by ID.** Only partly. `gallformers_taxon_id` picks among the taxa the name matches (resolver.ex:277-297). It can't force a name that doesn't match: that gets flagged `supplied_id_disagrees` and stays unresolved. Since the base declares each taxon by its own accepted name and rank, taken from the tree the skeleton just built, every name matches, and the ID settles the 12 accepted names that more than one taxon carries. The 37 taxa whose accepted name is also another taxon's synonym come back ambiguous, and the supplied ID settles them too. "Synonym held valid" fires only when the single match is a synonym (resolver.ex:435), which doesn't happen when stating accepted names. No change is needed for the base, but a mismatch would show up as a blocking queue item, not as an error. That's a useful check, but it holds the package.

## 3. Scale

**One package doesn't work.** A package has one Source (common.schema.json `source`; source_step.ex:56), so the base is at least three packages anyway: the legacy layer, the Gallformers undated exclusions, and the Gallformers dated confirmations. A single legacy gall batch (~43,500 Facts plus ~4,000 Galls and ~4,000 taxon refs) would fail in four places:

1. `store_resolution` inserts every taxon and Gall statement in one `Repo.insert_all` (import.ex:760), and `record_applied` does the same for every Fact statement (import.ex:3112). At about 11 columns a row, PostgreSQL's 65,535 bind-parameter limit caps that at ~5,900 rows.
2. Each Fact takes a transaction-scoped advisory lock (assert.ex:163; act_facts.ex:212), and a batch applies in one transaction (import.ex:2993-3017). That's the lock-table overrun `LegacyFacts` chunks at 500 to avoid (legacy_facts.ex:30-46).
3. `write_all` appends with `outcomes ++ [x]` (apply_gall.ex:430; apply_taxonomy.ex:260), which is quadratic: about 10⁹ list copies at 43k Facts.
4. A 10-minute all-or-nothing transaction.

**Chunked works.** Per Inducer genus is too uneven: 391 groups, the largest with 337 Galls and ~6,700 attributions. Chunk per ~50 Galls instead (~730 Facts), which is about 80 legacy gall packages, about 80 confirmation packages (or fewer, since only undescribed Galls have them), 1 exclusion package, and ~15 taxonomy packages of ~500 acts. These are in the size range the import has already handled (the Field Guide package wrote ~600 Facts).

**Time (estimate, unmeasured).** Per c90c (`.mull/matters/c90c-*.md`, after 14c19024), writing costs ~3.5 ms per Fact (~25 small queries: attributions, evidence, names, Carbonite rows, locks), and re-resolving costs ~16 ms per Gall.

- **Writing:** 65,800 attributions × 3.5 ms ≈ 4 min. The direct migration pays most of this already, since it goes through the same writers, and the whole run takes ~3 min today (803b-body.md:36).
- **What the package route adds:** a find before each assert plus the delta lookups (diff.ex:73-112), attribution-name rows, and batch-statement rows. Each package is also resolved twice, once on submit and again before its batch is applied (import.ex:2976-2991), so ~4,000 Galls × 16 ms × 2 ≈ 2 min. Galls named by ID skip matching, so probably less. On top of that, each batch loads all of the Source's existing gall attributions (apply_gall.ex:222), which grows to ~44k: ~100 batches × ~25k rows, tens of seconds.
- **Total:** roughly 6-10 minutes against ~3 today. That's fine for a maintenance window, but measure it before relying on it.

**Queue.** These packages need no `review.json` and are approved automatically when nothing blocks them (import.ex:2841-2906), so a clean base raises no blocking items. What could still appear:

- unresolved or ambiguous names, if a declared name and the tree disagree (blocking, and a useful signal);
- `:generation_outside_group` items for existing Galls, since the check runs on every Gall in the batch, not only new ones (apply_gall.ex:654-671). The count is unmeasured; only 7 group mappings exist;
- same-date conflicts (apply_gall.ex:425 `conflict_items`), which the migration ignores today. On dev no migrated Fact is contested, so expect none;
- `:trait_term` questions in the Gallformers confirmation batches, if a value's name isn't a placed term. These never hold approval.

There won't be thousands of items as long as the names match.

**Other mechanics.**

- The import stores package files in the private bucket. With `--no-s3` the bucket is a mock (private.ex:83-108; migrate.ex:111-131), so a local rehearsal needs the `LocalAdapter`.
- Every applied batch appends a `:batch_applied` replay-log entry (import.ex:3010-3014), and the migration never clears `replay_log` (catalog_migration.ex:17, 159). Base packages would therefore pile up in the log on every run, and at cutover the exported preview log would try to re-register them. Base packages need an unlogged apply, the way plant merges have `apply_merge_unlogged`, or stable keys plus a replay rule.
- Run them inline, inside `Catalog.without_gall_index_refresh/1`. If Oban is running, `enqueue_package` hands them to a job (import.ex:2753-2766), which would refresh the index per Fact.

## 4. How to check "via packages" equals "direct"

Existing pieces to build on:

- **Report reconciles.** `LegacyFacts.reconcile`, `LegacyTaxonomy.reconcile`, `Ranges.reconcile` and `Aliases.reconcile` (catalog_migration.ex:275-280) compare planned counts with the attributions held, per Source. They count rows only.
- **`Catalog.find_fact/2` / `Taxa.find_act_fact/2`.** These find a Fact by natural key without writing, so a planned assertion can be looked up in the result.
- **`Import.StableRef`.** Taxon refs by name, rank and kingdom, Galls and plants by ID, Sources by title. Higher-taxon IDs change between runs, so a comparison across two databases needs these.
- **`Taxa.Sync.check/0`** (`mix gallformers.taxa.check_sync`, sync.ex:524). Rebuilds the tree from the Facts; if it's clean, the taxonomy packages and the skeleton tree agree.
- **`test/prod_data/invariants_test.exs`.** Invariants on the converted data: display names, at most one current Inducer, Hosts in Plantae, ancestry, `gall_index`.
- **`mix gallformers.catalog.id_parity`.** Compares the old and new ID tool results, which exercises Hosts, Traits and ranges end to end. Run it on both builds and diff the output.
- **The migration tests** (`test/gallformers/catalog_migration/legacy_test.exs`, `legacy_taxonomy_test.exs`, `skeleton_test.exs`, `test_seeds_test.exs`). They assert on the resulting rows, not on how the rows were written, so they carry over unchanged as regression tests.

Missing: a field-level comparison. Proposed as one check on two levels.

- **Plan level, inside one run.** The migration already computes each kind's plan as `{kind, key, attribution}` (legacy_facts.ex:72-84, legacy_taxonomy.ex:51-88, ranges.ex:466-496, aliases.ex:239-245, undescribed_galls.ex:30-55). The package builder turns that same plan into packages. Afterwards, look up every planned assertion with `find_fact` and compare the Source's attribution field by field: stance, `stated_on`, statement text, value or authorship as written. Also require that the Source holds nothing more than the plan. This replaces the counts with an exact check.
- **Database level, two builds of one production copy.** Dump every Fact and attribution keyed by stable refs, plus the tree, Gall rows and `gall_index`, and diff them.

Either level must explicitly ignore or normalise the differences the import path adds on purpose: `attributions.batch_id`, `attribution_names` rows, `attributions.term` on Traits, `import_*` rows, and the Carbonite transaction labels.

## 5. Verdict for Jeff

**Feasible.** The migration's Facts can go through the import path, the database can be checked to equal today's (apart from the bookkeeping the import adds), and the skeleton copy, base packages, then later packages in order become one mechanism. The Fact-writing code is already shared; this puts the contract, validation and resolution in front of it.

**Biggest pieces of work**

1. **Addressing the undated base in a package.** A Source form for the legacy data (and undated Gallformers statements for the 324 exclusions), plus three small contract additions: alias kind (125 former labels), root placements (91), and undated statement evidence. Each one goes through the schema, `validate.py`, the validator, the apply code and the producer docs.
2. **A package builder** that turns each kind's existing plan into chunked packages of about 50 Galls. It should extend `GallformersFragment` rather than duplicate it, and declare taxa by accepted name, rank and `gallformers_taxon_id`.
3. **Make the import path fit for bulk use:** chunk the `insert_all` calls, replace the quadratic appends, keep base packages out of the replay log (an unlogged apply), make package files readable in rehearsals, and run inline with no index refresh.
4. **The comparison harness** (§4), at plan level in the test suite and at database level on a production copy.
5. **Ordering at cutover:** skeleton, then the legacy base, then Gallformers' base, then the replayed log. This includes deciding the dates on the undescribed-Gall confirmations (next section).

**Risks**

- About twice the run time (estimated, not measured).
- A name mismatch between the skeleton tree and a declared name turns into a held package instead of a crash. That's good for correctness, but a strict run must treat any open item as a failure.
- Small, intended differences (term, attribution names, batch IDs) need agreeing once, or the comparison stays noisy.
- New post-apply queue items (generation outside its group) that today's migration never raises.
- Maybe already a bug today, worth checking: the undescribed-Gall confirmations are dated the run day (the cutover date, undescribed_galls.ex:8-12). A curator's Gallformers statement on the same Fact, made in preview and dated earlier, is "older" when the log is replayed and gets dropped (diff.ex:96-97, 119-127). That includes a denial. It happens on either path.

**Incremental path: yes, one kind at a time behind the comparison.** Keep each module's `plan` as the one statement of what to write, and swap its `assert_all` for "build and submit packages" kind by kind, with the plan-level comparison test green at each step:

1. Legacy gall common-name aliases (smallest; needs only the base Source form).
2. Legacy Traits.
3. Legacy Inducers and Hosts.
4. Undescribed-Gall confirmations (already expressible).
5. Range `only` and the exclusions (needs undated statements).
6. Legacy taxonomy (needs root placements).
7. Former labels (needs alias kind).

The skeleton modules stay as they are throughout. The four that write their own SQL (`host_range`, `taxon_wcvp`, images, keys) and the direct `generation_group_taxa` insert are bulk re-keys of rows the migration doesn't own, or have no other writer. They can wait for a separate decision on whether "one code path" covers bulk re-keys.
