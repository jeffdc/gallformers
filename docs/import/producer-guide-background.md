# Gallformers import: decisions

Why the import contract in `priv/import/` is the way it is, and what Gallformers does on its side. The contract (`PRODUCER_GUIDE.md`, the schemas, the vocabularies) holds the rules a producer follows. The evidence for most decisions is the pipeline trial in `services/import-producer/README.md`.

## The package and its phases

- **Six phases:** Document, Taxonomy batch, Gall batch, Validate, Review, Respond. Each is a smaller, checkable task.
- **Validation runs before review,** so the paid review never spends effort on mechanical errors. A package is ready when `validate.py --review` passes.
- **`document.json` is required,** so every quote names its document item and can be verified mechanically. A Source that can't be converted produces no package.
- **Review uses two models** and merges their findings: on real batches they catch different problems.
- **Review reports; Respond decides.** The producer answers each finding once: it fixes what it agrees with, and a disagreement goes to a curator at intake (carried in `review.json`). Fix-and-re-review loops didn't converge. Agreed fixes aren't reviewed again, an accepted risk.
- **Each finding and answer carries a one-sentence `summary`,** shown to the curator first, with the full `reason` behind it.
- **An empty taxonomy batch** says phase 2 ran and found no acts; with `replace` it also clears acts wrongly attributed to the Source earlier.
- **The taxonomy batch is approved before the gall batch** that depends on its names.
- **A website's access date and URL** come from whoever fetches the page.

## Rules for every batch

- **Recency and stances decide between Sources** (the newest authorship date wins, plus explicit stances), so the producer never guesses IDs, invents novelty or infers denials from silence: those errors would pass validation unnoticed.
- **Gallformers resolves names and Galls itself,** since a wrong ID is worse than none. Optional ID fields exist for producers that know them.
- **`as_written` on every controlled value** makes each mapping reviewable and shows where the vocabulary should grow. Traits carry the Source's term instead.
- **Hedges stay out of Facts** (rule 7): uncertainty belongs to the Source's wording. A statement made outright stays one even if the Source says later work may revise it.
- **Denials only correct published statements** (rule 6): contrasts, absences and rejected unpublished reports have nothing to withdraw. For a multi-valued Trait only an explicit denial withdraws a value.
- **Facts come from the Source's treatment of its subject;** Galls only in an introduction or caption produce nothing. Deliberate contrasts within the subject count.
- **Entries a Source publishes as unverified are statements:** the authors state them while saying they couldn't check them, and holding them beats losing them. Unnamed ones become undescribed Galls.
- **Editorial and derived fields stay out** (abundance, "undescribed", range-confirmed, data-complete, images, Gall names, Hosts' ranges): Gallformers owns or computes them.
- **No stated licence means All Rights Reserved,** unless the work is public domain. **The date is the one the document prints;** a curator may correct it.
- **`name_as_written` is verbatim,** so it matches the quotes; `name_reading` repairs damaged letters only. A common name becomes a scientific name only where the Source pairs them.
- **A Host named only by a common name is declared by it** (`common_name: true`, "the black oak"). Which plant is meant is a curator's question, with the passage in view: Gallformers suggests plants of that name but never decides, since common names are ambiguous and Sources can be wrong.
- **Every `unmapped` entry has a `topic`,** so curators review set-aside statements grouped by subject.

## Taxonomy

- **Five act kinds** (name, placement, synonymy, split, common name), each one checkable statement. **`status_as_written`** keeps what they can't say (repeated synonymy, misspellings, nomina dubia) without a vocabulary to maintain.
- **Only acts the Source makes or adopts.** Using a name, headings and passing classification are context; this line made runs consistent.
- **Misapplied names carry `sensu`,** so a correction doesn't sink the real species into a synonym.
- **Provisional names and formal descriptions count as new,** with or without "n. sp.". Novelty is claimed once, in the taxonomy batch; the gall batch's taxa are references.
- **Assigning old records after a split is curator work;** a Source rarely supports it.
- **Plant taxa come from WCVP;** acts on them are out of scope except for gall-forming plants.
- **Taxa above family are wanted** (parasitoids are often known only to order); lumps and splits above family are not supported.

## Galls

- **A Gall is a catalog entry,** identified by Inducer, generation, Host, and plant part when two Galls of one Inducer share a Host.
- **A generation is a life-cycle stage that induces a clearly different Gall.** Repeated broods inducing the same Gall are one Gall with no extra value, since a value would split it into entries nobody could tell apart. A seasonal multivoltine Gall takes `summer` only when the Inducer has a different Gall in another season.
- **Generation values come in groups mapped to taxa:** heterogony to Cynipini; seasonal to Cecidomyiidae and *Procecidochares*; rust stages to Pucciniales; aphid life cycle to Aphididae, Phylloxeridae and Adelgidae. Groups confine each Inducer to its own life cycle's values and drive Gall names and the ID tool's generation filter. A Gall's groups are its Inducer's nearest mapped ancestor's; with none mapped, every group mapped below its taxon applies. The list lives in the database and is published to `traits.json`.
- **Every aphid generation that induces its own gall gets a value;** those that induce none get none.
- **The validator checks generation values only against the list;** the package lacks the Inducer's ancestry, so Gallformers checks the group on import.
- **Species-level statements attach to a Gall** only when the Source ties them to a generation or the species has one Gall; copying to both would claim what the Source didn't describe.
- **Hosts are the species the Source lists;** a genus only when it names none, since a genus widens the range. Plants a Gall was found under and an aphid's secondary hosts are not Hosts.
- **Range follows from the Hosts' ranges,** so a batch states only exceptions (exclude, only); the newest wins.
- **No inclusions:** a Gall's range never goes beyond its Hosts'. An occurrence where no Host grows is evidence about a Host's range, stated as a recorded occurrence.
- **Recorded occurrences** (where, and when and at what stage if said) are a Fact that feeds the range map and phenology. They aren't Observations; any Observations behind them are cited as evidence.
- **Descriptions are direct quotes only,** verifiable and the Source's own. Summaries are Gallformers'.
- **Hyperparasitism** is to be derived from chains of `parasitoid_of`; not built.

## Gallformers ID Notes

- **No look-alikes concept:** look-alikes follow from matching Traits.
- **A note is Gallformers' document for its Gall,** shown whole. Its Facts (Hosts from iNat Observations, undescribed Galls' descriptions, recorded occurrences, adjudications between Sources) are extracted with quotes like any Source's (`GALLFORMERS_STATEMENTS.md`); a "tentative" Host is a Fact with its one Observation as evidence. Commentary stays in the text; passages copied from papers belong to those papers.
- **A batch reading a note** names its Gall and date, quotes the note as one item, and dates every statement by it. One note is one package, with an empty taxonomy batch.

## Evidence

- **Quality rests on checks the system can make:** every quote is verified against its item, and statements are sampled for human checks.
- **No character offsets from producers,** which LLMs can't produce reliably; Gallformers locates each quote.
- **`page` is the printed page;** the PDF page comes from the item's provenance.
- **`cites`** keeps the origin of repeated claims visible; a cited claim counts at the citing Source's date.

## Vocabularies

- **A value means its definition;** the term is shorthand. `traits.json` holds definitions and common mappings.
- **Trait values are categories, with the Sources' own terms kept under them.** Mapping each Fact's wording to a value was inconsistent and sometimes forced; mapping once per term fixes both.
- **A trait Fact carries `term`** (the Source's short phrase for one value, verbatim and found in the quote), **`category`** (the producer's suggestion, or `null`; never forced) **and `depends_on_gall`.** A term naming several values or alternatives the Gall varies between becomes one Fact per value. Only a term that leaves the value open is `null`.
- **`leaf` is a plant part value** for "on the leaf" with nothing more precise, so no side is guessed. The ID tool matches it with every leaf value.
- **A term that fits nothing is a trait Fact with no category,** shown on the Gall's page, not in the ID tool, and counted to show where a category is missing.
- **The reviewer places every term blind,** without the producer's categories. A term is placed for every Source only when readers agree independently; a split goes to a curator; agreed placements are spot-checked, since two LLMs can share a blind spot.
- **Ambiguous terms** ("swelling") never map automatically; the producer chooses per Gall and flags `depends_on_gall`.
- **Format 3 packages are still read,** with only already-placed terms mapping.
- **Mappings decided:** swelling to tapered swelling, abrupt swelling or stem club; inflorescence, raceme, catkin, ament to flower; woody, hard to stiff; perpendicular to erect; oval, ovate, ovoid, ellipsoid to globular; smooth, glossy, polished to hairless; rough to mealy; fleshy to succulent; pithy to spongy; a single central cell to monothalamous. Rare terms stay uncategorised until counts show what recurs.
- **Oak apple** has an outer shell that never fills the gall. **Colour** is what you see, covering included. **Detachable** is single-valued; `both` means ambiguous.
- **Season is when the Gall forms and grows,** not when it is seen or the Inducer emerges; Winter only where the Host grows in winter. Today's season tags carry over only as legacy Facts, which any Source outranks.
- **Versions:** `format_version` changes only for breaking changes to the shape. The vocabulary files share a dated `vocabulary_version` and are generated from the database by `mix gallformers.import.vocab`, never edited by hand.
- **`non-gall`** is out of scope.

## What Gallformers does on import

A batch that fails is reported, not imported.

1. **The taxonomy batch is applied first,** and gall names resolve against it: today's taxonomy alone would merge taxa the Source keeps apart. Acts are recorded, new taxa created, and acts that disagree with Gallformers' taxonomy go to a curator; the tree follows only once one accepts (`Gallformers.Import.ApplyTaxonomy`).
2. **Every taxon name resolves** (current names, synonyms, `name_reading`; case, "var.", subgenus and hybrid sign normalised; abbreviations expanded from genera the document names; 19th-century "C. q. spongifica" names tried as a fused epithet), or is flagged. **No fuzzy matching:** it joined different species.
3. **Unresolved Host names are resolved before the gall batch,** since WCVP is unreliable for old gall Sources' names: an admin adds a synonym or the plant for each.
4. **Every Gall resolves to one entry** or goes to the admin queue with a proposed match and its reason. Undescribed Galls match by genus, Host and the words of the entry's name. Nothing ambiguous is applied automatically, and a generation outside its Inducer's groups goes to the queue.
5. **Disputed findings** appear at intake with the statement, its quote and both reasons.
6. **Supplied IDs** must agree with their names and descriptions.
7. **Structural checks:** `host_of` subjects are plants; no acts on plant taxa except gall-formers; Gallformers statement batches use `add`.
8. **Each quote's span** is recorded.
