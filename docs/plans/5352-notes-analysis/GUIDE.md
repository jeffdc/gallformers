# Labelling guide: Gallformers ID Notes

Each record is one note attached to one Gall page on gallformers.org (a plant-gall database), split into sentences (sid = species_id.paragraph.sentence). `undescribed` = the Gall is an undescribed species (a morphotype named by Gallformers, e.g. "Unknown (Cynipidae) q-alba-leaf-gall"); otherwise it is a named, described species.

## Sentence kinds (give each sentence exactly one `kind`, plus `also` for a clear second kind, else null)

- DESC: what the gall looks like or is made of: shape, colour, size, texture, position on the plant, walls, cells, contents, how it changes as it ages. "A globular bud gall on Quercus alba." "The galls are thin-walled." Also the host and plant part stated as part of the description.
- OBS: a record of where and/or when the gall was seen: "Observed in Texas in June", "Seen in Riverside County, CA in late March", "Found on Celtis reticulata in January in New Mexico [here](inat link)", "A similar gall was observed on Quercus rugosa in Arizona". Usually carries an iNaturalist link. If the sentence also gives a new host, use OBS with also=HOST_ADD only if it says the host was ADDED.
- HOST_ADD: says a host plant has been added to (or is used as) this Gall's host list, and why: "Quercus geminata is added as a host based on this observation", "added tentatively as a host based on this unconfirmed observation", "Solidago rugosa added as a host per Eiseman 2024".
- INDUCER: evidence or reasoning about who induces the gall or its life cycle: rearing, larvae/frass found, genus confirmed by an expert, "likely the agamic generation of X", "induced by a Contarinia species based on this BugGuide report", "COI analysis suggests".
- ID: identification guidance: how to tell it from similar galls, what it is confused with, which traits identify it, what's needed to identify it, "similar to X but differs in", lists of distinguishing traits, how observations should be identified on iNaturalist.
- TAX: taxonomy or nomenclature: synonymy, validity, splits, name history, who described it and when, generic placement, "the name may belong to that morphotype".
- LIT: what the literature says and weighing it: a source's claim, conflicts between sources, errors in a source, "our current interpretation follows Gagne", "Russo 2021 states ... This seems to be a mistake", host lists in the literature, quotations from a source (a quoted key couplet or description from a paper is LIT).
- REF: a pointer elsewhere with little content of its own: "See BugGuide", "For info see ...", "Photos can be found in Russo 2006 p. 110", "This is Joyce Gross' gall type #21", a bare URL.
- RANGE: distribution in general, not one sighting: "Found frequently throughout the Western US", "introduced from Europe", "only known from Florida", "range ... limited to the northeast US".
- BIOLOGY: life history, phenology, ecology not about identification: emergence times, parasitism, host-plant damage, economic/pest notes, "adults emerge in August".
- CURATION: about Gallformers' own data or page, not about the organism: placeholder hosts ("Salix interior used as a placeholder"), "several similar galls have been included here", "this is a scale insect, not a gall; included because", "verifiable visual resources have not yet been established", "the photo shows", how iNaturalist handled a split, notes to readers/requests ("If anyone raises a moth..."), dated remarks about edits.
- HEADER: residue such as the species name repeated alone, a common name alone, "Hosts:", a list item that is just a plant name, or an empty fragment.
- OTHER: anything else (say what in `why`).

## Per note

Also give the note one `hyp` label (Jeff's starting hypothesis):
- UNDESC_DESC: the note is (mostly) a description of the gall as Gallformers observed it (morphology and/or where/when seen), the kind of content that would be a primary description if this gall were published.
- PURE_ID: the note is (mostly) identification guidance / commentary that belongs in an editorial "ID notes" field: comparisons, how to tell apart, taxonomy remarks, literature adjudication.
- OTHER: neither (e.g. only host additions, only observation records, only pointers, curation remarks).
- MIXED: substantial parts of two or more of the above.

## Output

Write one JSON object per note, one per line, to the output file you are given, in the same order as the input:
{"species_id": "...", "hyp": "...", "sentences": [{"sid": "...", "kind": "...", "also": null, "why": null}]}
`why` only for OTHER or when the choice was hard (a few words). Label every sentence. Don't skip notes. Don't paraphrase the text.
