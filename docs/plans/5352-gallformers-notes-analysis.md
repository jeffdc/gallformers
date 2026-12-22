# What the Gallformers notes contain (item 5352)

The 1,330 notes of Source 58, "Gallformers ID Notes", in the production snapshot of 2026-11-13 (`gallformers_snapshot_20261113`): 783 on undescribed Galls, 545 on described Galls and 2 on Hosts. Read-only analysis; nothing is decided here. Mark it up anywhere: the `Jeff:` lines are there for your answers, but write wherever you like.

## The short answer

- **Your hypothesis mostly holds, but "other" is big.** About 60% of undescribed Galls' notes are descriptions, and about 45% of described Galls' notes are pure ID notes. The rest is mostly three formulaic kinds the hypothesis doesn't name: **host additions** ("Quercus geminata added tentatively as a host based on this unconfirmed observation"), **sightings** ("Observed in Texas in June", with an iNat link) and **pointers** ("See BugGuide", "This is Joyce Gross' gall type #21").
- **Notes mix kinds.** About 30% of notes hold two or more kinds of content, and 15% of paragraphs do. Sorting whole notes forces a choice on each mixed one; sorting sentences doesn't.
- **Code recognises the formulaic kinds well and the prose kinds badly.** Keyword rules find host additions, sightings and pointers at about 90% precision and recall. Telling description from ID commentary inside free prose, they get about 3 sentences in 4 right, and the Gall's undescribed flag alone does nearly as well.
- **So the proposal (option C below):** split each note into sentences; code pulls out the formulaic kinds and handles them itself; the rest of the prose goes by the Gall's flag, undescribed Galls' to Source processing and described Galls' to the ID Notes field. Two leaks to decide on: ID commentary inside undescribed descriptions (about 15% of their sentences) and Facts inside described Galls' notes (about 16% of theirs).

## How this was measured

- **Units.** Each note split into paragraphs (blank lines) and sentences (a splitter that knows "sp.", "et al.", "Q. alba"): 4,246 sentences, 3.2 per note. 940 notes (71%) are one paragraph; the median note is 269 characters, the longest 5,760.
- **Labels.** A stratified random sample of 300 notes (176 undescribed, 124 described; 962 sentences) was labelled sentence by sentence into the kinds below by four Claude agents, each reading its notes against a written guide (`GUIDE.md`) and using no keyword rules. No person labelled them; I spot-checked 40 random labels and found all defensible, about 4 arguable (taxonomy against literature, mostly). Each note also got your hypothesis's label. Where this page says "the readers", it means those agents. Percentages from the sample carry roughly ±7 points (undescribed) and ±9 points (described) at 95%.
- **Code.** A keyword classifier (ordered regular expressions, one kind per sentence) was tuned on half the sample and measured on the other half. Its numbers below are from the half it never saw.
- **Files** (`docs/plans/5352-notes-analysis/`): the guide, the sample, the labels, the classifier and the scoring script. To rerun, export `notes.csv` with the `\copy` in *Rerunning* at the end.

## What's in the notes: the kinds of content

Share of sentences in the labelled sample, and the estimated number of notes holding at least one sentence of that kind (sample share scaled to 783 undescribed and 547 described notes).

| Kind | What it is | Sentences, undescribed | Sentences, described | Notes holding it (est.) |
|---|---|---|---|---|
| Description | What the gall looks like: shape, colour, size, position, walls, cells, contents | 39% | 7% | ~560 (65% U, 10% D) |
| Sighting | Where and when seen: "Observed in Florida in June", usually with an iNat link | 24% | 4% | ~580 (64% U, 15% D) |
| ID guidance | How to tell it from similar galls, what it's confused with, which traits identify it | 7% | 22% | ~300 (15% U, 33% D) |
| Literature | What sources say, conflicts and errors in them, quotations, "our interpretation follows Gagné" | 5% | 21% | ~255 (7% U, 37% D) |
| Taxonomy | Synonymy, validity, splits, name history, "this may be Kinsey's N. dubius" | 3% | 16% | ~170 (6% U, 22% D) |
| Inducer evidence | Rearing, larvae or frass found, genus confirmed by an expert, "likely the agamic generation of" | 8% | 3% | ~190 (20% U, 6% D) |
| Host addition | A host added to the Gall's list, and on what evidence | 1% | 9% | ~170 (4% U, 25% D) |
| Pointer | "See …", bare URLs, "Photos in Russo 2006 p. 110", "Joyce Gross' gall type #21", citations | 5% | 4% | ~150 (11% U, 12% D) |
| Curation | About Gallformers' own page or data: placeholder hosts, "similar galls included here", "not a gall", requests to readers | 3% | 5% | ~145 (9% U, 15% D) |
| Biology | Life history, phenology, damage, pests, parasitism | 1% | 4% | ~70 |
| Range | Distribution in general: "known only from Arizona", "introduced from Europe" | 1% | 2% | ~55 |
| Residue | Headings, a repeated name, "Hosts:", list fragments | 2% | 3% | ~40 |

Examples, one per kind:

- Description: "A moderately sized, sparsely to densely long-hairy globular gall narrowly attached near the midrib on the lower side of leaves of Salix bebbiana, single or in rows along the length of the leaf." ([3679](https://gallformers.org/gall/3679))
- Sighting: "Observed on Quercus gambelii in Utah in [July](https://www.inaturalist.org/observations/89389841)." ([2446](https://gallformers.org/gall/2446))
- ID guidance: "However, when the latter is hairless and its glaucous coat is rubbed off, it tends to be shiny, while celtidisglobula galls are never glaucous and generally matte." ([1325](https://gallformers.org/gall/1325))
- Literature: "Russo states that this is a monothalamous gall, but Weld's drawing shows four cells." ([1035](https://gallformers.org/gall/1035))
- Taxonomy: "This may be Kinsey's Neuroterus dubius." ([2120](https://gallformers.org/gall/2120))
- Inducer evidence: "Adults were reared in New Mexico and identified as an undescribed Contarinia species." ([3973](https://gallformers.org/gall/3973))
- Host addition: "Quercus cornelius-mulleri added as a host based on an observation in California in April." ([1560](https://gallformers.org/gall/1560))
- Pointer: "This is Joyce Gross' gall type #20." ([2017](https://gallformers.org/gall/2017))
- Curation: "Rosa woodsii added as a placeholder, likely not the correct host." ([1395](https://gallformers.org/gall/1395))
- Biology: "High concentrations of A. ailanthii on leaf surfaces can kill off the leaf, causing curl, discoloration, and death." ([1835](https://gallformers.org/gall/1835))
- Range: "Known only from Arizona." ([3071](https://gallformers.org/gall/3071))

Jeff:

## How the kinds combine in a note

In the sample, the most common shapes (D description, O sighting, I inducer evidence, E ID/literature/taxonomy, H host addition, C curation, P pointer):

- **Undescribed (176):** D+O 57, D+O+E 14, O alone 13, D+I+O 11, E alone 10, D alone 9, C alone 8, D+I 5, P alone 4, I alone 4, H alone 3.
- **Described (124):** E alone 33, H alone 16, E+H 9, O alone 7, C+E 6, C alone 4, E+O 4, P alone 4, E+biology 4, E+range 4.

Your hypothesis's labels on the same sample:

| | Description | Pure ID | Other | Mixed |
|---|---|---|---|---|
| Undescribed (176) | 104 (59%) | 15 (9%) | 41 (23%) | 16 (9%) |
| Described (124) | 5 (4%) | 54 (44%) | 55 (44%) | 10 (8%) |

"Other" is mostly sightings alone, host additions alone, curation remarks and pointers.

## Proposed categories

Three options. Counts are estimates for all 1,330 notes, from the labelled sample.

### Option A: your starting hypothesis

Undescribed-Gall descriptions, pure ID notes, other. Code recognises the first two by the Gall's flag: undescribed means description, described means ID notes. At sentence level that's right for about 73% of sentences, counting sightings and host additions on undescribed Galls as description. It leaves "other" undefined at about 425 notes, a third of the whole, and sends host additions on described Galls into ID notes.

Jeff:

### Option B: seven note-level categories

Each note goes in one category, decided by the kinds of its sentences.

| Category | Rule | Notes (est.) |
|---|---|---|
| Description | Undescribed Gall, and 60% or more of the sentences are description, sighting, inducer, biology or range | ~575 (512 U, 62 D) |
| ID notes | 60% or more ID, literature, taxonomy, curation or pointer, and no host addition | ~320 (80 U, 238 D) |
| Mixed | Neither | ~155 (53 U, 101 D) |
| Sightings only | Only sightings (and pointers) | ~100 |
| Host additions only | Only host additions (with sightings or pointers) | ~90 |
| Curation only | Only curation remarks (and pointers) | ~60 |
| Pointers only | Only pointers | ~35 |

Code using the keyword rules puts 73% of the sample's notes in the same category as the labels. The misses are mostly ID notes called descriptions (14 of 300) and descriptions called mixed (14). It still needs an answer for ~155 mixed notes.

Jeff:

### Option C (recommended): sort sentences, not notes

Split every note into sentences. Code handles the formulaic kinds wherever they appear; the remaining prose goes by the Gall's flag.

| Category | How code recognises it | Measured on unseen sentences | Proposed handling (yours to decide) |
|---|---|---|---|
| **Host additions** (~190 sentences in ~155 notes, 4/5 on described Galls) | "<binomial> (is) (tentatively) added as a host", "Host <binomial> added", "placeholder" | precision 92%, recall 92% | Code parses the host, the "tentatively" or "unconfirmed" flag and the evidence links into a host Fact, evidence an iNat Observation where there is one. 162 of the 191 cite iNat; 4 cite a paper. |
| **Sightings** (~720 sentences in ~580 notes, 4/5 on undescribed Galls) | "observed / seen / found … in <place> … in <month>", "A similar gall was observed on …", or an iNat Observation link with "observed" | precision 83%, recall 89% | Code parses place and month into range and season Facts, evidence the linked Observation. 478 of the 723 sentences code finds name both a US state, Canadian province or Mexico and a month; 294 carry a link. The rest go with the description. |
| **Pointers** (~150 notes) | Starts "See" or "For more info", a bare URL, "gall type #", a citation ("Plant Disease 72:580-582") | precision 96%, recall 92% | Kept as links on the Gall, or as citations of the Source they name, not as Facts. |
| **Description** (the rest of undescribed Galls' prose, about two-thirds of their sentences) | The Gall is undescribed | — | Processed as a Source, as you've decided (Jeff, 2026-11-15). |
| **ID notes** (the rest of described Galls' prose, about 80% of their sentences) | The Gall is described | — | The editorial ID Notes field, as in your hypothesis. |

On the labelled sample this sends 78% of sentences where the readers did. The full keyword classifier, which also tries to split description from ID commentary inside prose, does only a little better (80%) at the cost of rules that are hard to trust: within prose it confuses description with ID guidance and taxonomy with literature (precision 73–94%, recall 57–85% for those kinds).

What this leaves, each a question below:

- **ID commentary inside undescribed descriptions:** about 15% of undescribed Galls' sentences are ID guidance, literature or taxonomy ("Similar to but distinct from Diastrophus radicum on Rubus flagellaris"). Under option C they go to Source processing with the description.
- **Facts inside described Galls' notes:** about 16% of described Galls' sentences are description, inducer evidence, biology or range ("The galls of this species are often associated with spots of yellow-red discoloration on the leaf"). Under option C they go to ID notes and become no Facts.
- **Curation remarks** (~145 notes) mix things code should act on (placeholder hosts, "this is not a gall") with page scope ("Several similar flower galls on E. farinosa have also tentatively been included here") and requests to readers. Code recognises them poorly (recall 21%), but the ones that matter are findable by name (below).

Jeff:

## Smaller things the sorting code has to know

- **Placeholder hosts (11 notes).** "Rosa carolina added as a placeholder, real host unknown", "Salix interior used as a placeholder", "Helianthus nuttallii given as host species only as a reasonable placeholder for 'sunflower'". The host on the old site is not a real host. Found by the word "placeholder"; 7 on described Galls.
- **Host additions naming a host not on the Gall now (10 of 175 parsed).** Ribes inerme, Quercus velutina, Q. phellos, Q. bicolor, Q. lobata and others: the note says the host was added, but the Gall has no such host today. Plus misspellings that match no plant (Quercus margarettae, Acillea alpina).
- **"Not a gall" (10 notes).** Scale insects, a leafmine, a mite that "does not cause galls (or even pseudogalls)", a sawfly that is "a leaf folder/roller, not a gall-inducer".
- **Notes on Hosts (2).** Quercus alba (an oak identification guide with Bark, Leaves, Twig and Habitat headings) and Quercus berberidifolia. Neither is about a Gall.
- **Legacy layout (14 notes).** The species name and common name repeated as a heading, then "Hosts:" and a list, e.g. Oligotrophus juniperi ([2148](https://gallformers.org/gall/2148)). Another 14 or so use `<b>GALL</b>`, `####` or bold headings.
- **Mixed link and markup styles.** Markdown links in most; HTML `<a href>` in 16 notes and other HTML tags (`<i>`, `<italics>`, `<b>`) in 13.
- **Other people's words.** Quotations from papers and websites (a key couplet from Gagné in a personal email, a Wikipedia paragraph, a herbarium description), and statements attributed to people: 17 notes cite a personal communication or email.
- **iNat evidence everywhere.** 472 notes link at least one iNat Observation, 879 links in all; 263 notes link another Gall on gallformers.org and 9 link a Source page. The Observations carry dates, which bears on item 76f1.
- **Dated remarks (about 11 notes).** "As of 4/2026 all opened galls have shown…", "POWO, accessed today, 7/8/2022": the only dates the notes themselves hold.

Jeff:

## Questions for Jeff

1. Which option: A, B, C, or something else?
2. ID commentary inside undescribed Galls' descriptions (about 15% of their sentences): processed with the description as part of the Source, also copied to ID notes, or both?
3. Description, inducer evidence and range inside described Galls' notes (about 16% of their sentences): Facts (processed like a Source), or ID notes only?
4. Host additions: become host Facts with their Observation as evidence, keeping "tentative" where the note says so? And the 10 whose host isn't on the Gall now: follow the note, follow the current data, or list them for you?
5. Sightings on described Galls (~80 notes): range and season Facts too, like the undescribed Galls' sightings?
6. Placeholder hosts: drop the host, keep it marked as a placeholder, or something else?
7. Pointers: links on the Gall, citations of a Source, or ID notes text?
8. Curation remarks and "not a gall" notes: ID notes, or handled one by one (about 150 notes)?
9. The two notes on Hosts (Quercus alba, Q. berberidifolia): an ID notes field on Hosts, or somewhere else?

## Rerunning

```
psql -d gallformers_snapshot_20261113 -c "\copy (select ss.id ss_id, s.id species_id, s.name, coalesce(gt.undescribed,false) undescribed, ss.externallink, ss.description, length(ss.description) len from species_source ss join species s on s.id=ss.species_id left join gall_traits gt on gt.species_id=s.id where ss.source_id=58 order by s.id) to 'notes.csv' csv header"
python3 evalc.py 2,3            # the keyword classifier against the held-out half of the labels
```

Run from `docs/plans/5352-notes-analysis/` with `notes.csv` beside the scripts. The classifier is a measuring tool for this analysis, not the sorting code the *Gallformers notes* phase will write.
