# Taxogall: open design work

Part of the [Taxogall plan](README.md): the design questions still open.

Each is settled before the work that depends on it; the decision table under [Child plans](README.md#child-plans) says which, and [Design and the UI](design-and-ui.md) holds their backlog.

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
