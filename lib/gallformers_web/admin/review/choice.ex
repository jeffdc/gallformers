defmodule GallformersWeb.Admin.Review.Choice do
  @moduledoc """
  One answer a curator may give a question
  (`GallformersWeb.Admin.Review.Questions`):

    * `label` — what it is, in the curator's words; `hint` — what it does.
    * `decision` — the decision map it sends
      (`Gallformers.Import.decide_queue_item/3`), or nil when the curator
      picks something first: then `picker` says what (`:plant`, `:taxon`,
      `:gall`, `{:trait_value, trait}`, `:place`, `:statement`: a Trait
      value, a Host or a place to state, `:galls`: a category, or none,
      for each Gall a Trait term covers, `:tree`: what a synonym becomes
      when the Source is right, `:generation`: the generation of a Gall to create, `:reason`: why a
      taxonomic statement is declined (a reason, required), `{:trait_values,
      trait}`: several values of a Trait, `:keep_galls`: which Galls a
      group of identical disputes is kept for, `{:new, kind}`: a
      taxon added by hand (`:plant` or `:taxon`), its name, rank, parent
      and a plant's range, `{:reading, name}`: the
      plant a Host dispute's Host name means, kept so, `:section`: one of
      `sections`, for a Host named by a common name) and
      `Questions.picked_decision/2` builds the map from the pick; `as` is
      the decision key a picked Trait value goes under, for a `:taxon`
      `"synonym"`: the Source's spelling is added as one,
      or for a `{:reading, name}` `"host_taxon_id"`: the Host is above
      species rank, so the plant picked is chosen for the dispute's
      statements only, its name not read as it.
    * `base` — for a `{:reading, name}` choice, the decision the pick adds
      to (`%{"keep" => true}`).
    * `proposed` — it is the item's proposed answer.
    * `tally` — who chose it, shown beside it whether recommended or not
      ("Chosen by the producer and checker 1, for all 10 Galls").
    * `effect` — what Decide does with it, when that is more than its
      hint; for a value picked, `%{value}` stands for the value (or the
      values) picked, `%{taxon}` for the plant a `{:reading, name}` reads.
    * `values` — for a `{:trait_values, trait}` choice, the values the
      readers chose, listed first and ticked to start with.
    * `sections` — for a `:section` choice, the sections to choose from;
      for a `{:reading, name}` choice, those its search lists first (the Host is a
      genus with sections): `%{id, name, common_name}` each,
      `common_name` nil when the tree holds none.
    * `pending` — the backend doesn't take this decision yet (`6611`
      Task 3): hide it until it does.
    * `inat` — a `:plant` or `:taxon` choice whose search also lists
      iNaturalist's taxa, to bring one in and answer with it ("Find it…",
      matter `cb28`).

    * `only` — what a `:taxon` choice's search is kept to (options of
      `GallformersWeb.Choices.taxa/2`: "Only the genus…" finds plant genera).

  What an answer shows besides its label (matter `d213`, Names and Galls
  steps):

    * `identity` — a taxon's or plant's identity line: `%{family, galls,
      hosts, host_count, synonyms, path, held}`, any key nil;
      `holding` — whether that taxon already holds the Source's name, in a
      line: `%{kind: :yes | :near | :no, text}`.
    * `comparison` — a Gall's side-by-side rows against what the Source
      says: `%{who, gall, rows: [%{label, source, gall, mark}],
      description: {source_text, gall_text}, meta, quoted_in, path}`.
    * `evidence` — a candidate's details beside what the Source says:
      `%{label, value, mark}` each, `mark` `:agree` (✓), `:differ` (≠) or
      nil where the Source says nothing of it.
    * `later` — a candidate past the third, behind "Show the other N".
    * `tags` — short labels beside it (`%{text, kind: :best | :conflict}`).
    * `generations` — for a `:generation` choice, `%{value, held}` each.
    * `prefill` — for a `{:new, kind}` choice, what its form starts with:
      `%{name, written, rank, parent}`, `name` the Source's spelling written
      out (nil for a common name, whose scientific name is written by
      hand), `written` the Source's words, `parent` the genus the tree
      holds by the name's first word (`%{id, name}`, or nil).
    * `note` — a line under the follow-up once chosen (where a new taxon
      goes in the tree).
    * `effects` — for a `:tree` choice, what each pick does (`:split`,
      `:synonym_of`, `%{taxon}` standing for the taxon picked).
  """

  @enforce_keys [:label]
  defstruct [
    :label,
    :hint,
    :decision,
    :picker,
    :as,
    :base,
    :identity,
    :holding,
    :comparison,
    :note,
    :tally,
    :effect,
    :prefill,
    later: false,
    evidence: [],
    values: [],
    effects: %{},
    tags: [],
    generations: [],
    sections: [],
    only: [],
    proposed: false,
    pending: false,
    inat: false
  ]

  @type picker ::
          :plant
          | :taxon
          | :gall
          | :place
          | :statement
          | :galls
          | :tree
          | :generation
          | :reason
          | :keep_galls
          | {:trait_value, String.t()}
          | {:trait_values, String.t()}
          | :missed_statement
          | {:new, :plant | :taxon}
          | {:reading, String.t()}
          | :section

  @type t :: %__MODULE__{
          label: String.t(),
          hint: String.t() | nil,
          decision: map() | nil,
          picker: picker() | nil,
          as: String.t() | nil,
          base: map() | nil,
          identity: map() | nil,
          holding: %{kind: :yes | :near | :no, text: String.t()} | nil,
          comparison: map() | nil,
          note: String.t() | nil,
          tally: String.t() | nil,
          effect: String.t() | nil,
          prefill:
            %{
              name: String.t() | nil,
              written: String.t() | nil,
              rank: Gallformers.Taxa.Rank.t(),
              parent: %{id: integer(), name: String.t()} | nil
            }
            | nil,
          values: [String.t()],
          evidence: [%{label: String.t(), value: String.t(), mark: :agree | :differ | nil}],
          later: boolean(),
          effects: %{optional(atom()) => String.t()},
          tags: [%{text: String.t(), kind: :best | :conflict}],
          generations: [%{value: String.t(), held: boolean()}],
          sections: [%{id: integer(), name: String.t(), common_name: String.t() | nil}],
          only: keyword(),
          proposed: boolean(),
          pending: boolean(),
          inat: boolean()
        }
end
