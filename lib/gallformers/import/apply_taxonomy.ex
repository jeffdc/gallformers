defmodule Gallformers.Import.ApplyTaxonomy do
  @moduledoc """
  Applying a taxonomy batch under the phase 1 rule (`9449` §3, Jeff
  2026-10-24), inside the batch's one transaction:

    1. **New taxa.** Each taxon the Source presents as new (`taxa[].new`,
       resolved `:new`) is created in the editorial tree — under the parent
       its `placement` act names when that parent resolves (or is itself
       new), otherwise unplaced (flagged `"unplaced"` for a curator). One a
       curator decided new is in the tree already
       (`Gallformers.Import.NewTaxonDecisions`).
    2. **Every act is recorded** as a Fact (`Gallformers.Taxa.assert_*`)
       with the Source's attribution: quotes as evidence, `status_as_written`,
       the name act's `authorship_as_written`, and the taxa it names
       (`attribution_names`). A name the tree holds as a synonym while this
       Source treats it as valid is recorded against the tree's taxon.
       Attributions are diffed like a gall batch's (`Gallformers.Import.Diff`),
       except that replacing the Source's statements leaves those no import
       wrote: a curator's statement credited to the Source in the taxonomy
       admin (`Gallformers.Import.TaxonomyStatements`) stays until the
       paper restates it.
    3. **A statement that differs from the tree is a question, never
       applied** (`f923` Task 6). An act that differs from the tree — a
       synonymy the tree does not hold, a placement under another parent, a
       name or rank other than the tree's (an authorship only one side
       gives is no difference), a common name it lacks, any split, or a
       denial of what the tree holds (`Gallformers.Import.TaxonomyQueue.difference/4`)
       — is recorded awaiting a curator's acceptance, and raises a
       `:taxonomy_acceptance` question in the taxonomy queue when it is
       newer than every statement that counts in its slot
       (`Gallformers.Import.TaxonomyQueue.question/3`; an older one is
       history). The tree follows it once a curator accepts it. A plant's
       act stays a `:taxonomy_disagreement` for a curator to apply
       editorially or leave (plant data is editorial), a first common name
       for a plant that holds none being new information, with no item.
       The name and placement a taxon created here, or by a curator's
       decision, is created with (its statements agreeing with the tree)
       are accepted with it: the curator created the taxon from the paper.
       So is the placement of one decided new and still unplaced.
    4. **Original combinations are history.** The name and placement acts
       of a taxon the resolver flags `"original_combination"` (the
       Source's original description of a combination the tree now holds
       as a synonym) write no Fact and raise no item: the act's statement
       records the name and parent as written and the taxon it now is, and
       is never a claim on the taxon's current name or place. Its parent
       need not resolve.

  A taxon skipped by a curator (`"skipped"`: decided skip, or its dispute
  decided skip) is not created, and the acts that name it are not written.

  A reading fix (`source.reading_of`, matter `87a1`) takes the Source's
  statement of an `unstated` act away (`Gallformers.Import.Diff.unstate/2`);
  what it states in its place is asked like any other difference, or, with
  `reading_of.accept`, accepted as the submitting curator.

  ## The context

  `run/1` takes a map: `:actor`, `:source`, `:batch` (with its decoded
  `content`), `:items` (the stored document's item IDs by ref), `:taxa` and
  `:galls` (the batch's resolved taxon and Gall statements by ref, decisions
  honoured), `:drop` (statement refs a curator dropped, with why) and
  `:set_aside` (the batch's decided set-aside items,
  `Gallformers.Import.SetAside`; only a gall batch writes what they state).
  """

  alias Gallformers.Facts
  alias Gallformers.Import.ApplyGall
  alias Gallformers.Import.Attributions
  alias Gallformers.Import.Diff
  alias Gallformers.Import.NewTaxonDecisions
  alias Gallformers.Import.TaxonomyQueue
  alias Gallformers.Taxa

  @doc "Applies the taxonomy batch in `ctx`."
  @spec run(map()) :: {:ok, map()} | {:error, term()}
  def run(ctx) do
    content = ctx.batch.content
    declared = Map.new(List.wrap(content["taxa"]), &{&1["ref"], &1})
    acts = List.wrap(content["acts"])

    with {:ok, taxa, created, updates} <-
           taxa(ctx, declared, NewTaxonDecisions.placements(content)) do
      diff = %{
        actor: ctx.actor,
        source: ctx.source,
        existing: Facts.list_source_attributions(ctx.source.id, "taxon_"),
        find: &Taxa.find_act_fact/2,
        assert: &Taxa.assert_act/4
      }

      refs = %{
        taxa: taxa,
        declared: declared,
        created: created ++ decided_new(ctx),
        decided_new: decided_new(ctx)
      }

      with {:ok, outcomes, questions} <- write_all(ctx, diff, acts, refs),
           stated = for({_ref, %{fact_id: id}} <- outcomes, is_integer(id), do: id),
           {:ok, removal_conflicts} <-
             Diff.remove_unstated(imported_only(diff), ctx.batch.mode, stated) do
        {:ok,
         %{
           statements: Enum.map(outcomes, &statement_row/1),
           updates: updates,
           queue: questions ++ ApplyGall.conflict_items(outcomes, removal_conflicts)
         }}
      end
    end
  end

  # A batch replacing the Source's statements removes only what an import
  # wrote: a curator's statement credited to the Source in the taxonomy
  # admin (no batch, `f923` Task 8) stays until the paper restates it.
  defp imported_only(diff),
    do: %{diff | existing: Map.reject(diff.existing, fn {_id, a} -> is_nil(a.batch_id) end)}

  # -- taxa --------------------------------------------------------------------

  # The taxa a curator's decisions created for the batch's names.
  defp decided_new(ctx) do
    for {_ref, %{resolution: :new, method: "decision", taxon_id: id} = s} <- ctx.taxa,
        is_integer(id) and "skipped" not in s.flags,
        do: id
  end

  defp taxa(ctx, declared, placements) do
    known =
      for {ref, s} <- ctx.taxa, id = known_id(s), into: %{}, do: {ref, id}

    new_refs =
      for {ref, s} <- ctx.taxa,
          s.resolution == :new and is_nil(s.taxon_id) and "skipped" not in s.flags,
          do: ref

    new_refs
    |> Enum.sort_by(&ref_number/1)
    |> Enum.reduce_while({:ok, known, [], []}, fn ref, acc ->
      case create(ctx, ref, declared, placements, acc, []) do
        {:ok, _id, acc} -> {:cont, acc}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  defp ref_number(ref) do
    case Integer.parse(String.slice(ref, 1..-1//1)) do
      {n, ""} -> n
      _ -> 0
    end
  end

  # A skipped taxon (decided skip, or its dispute decided skip) is no taxon.
  defp known_id(%{flags: flags} = s) do
    if "skipped" not in flags, do: unskipped_id(s)
  end

  defp unskipped_id(%{resolution: resolution, taxon_id: id})
       when resolution in [:resolved, :new] and is_integer(id),
       do: id

  # A name held as a synonym while this Source treats it as valid: its acts
  # are recorded against the tree's taxon.
  defp unskipped_id(%{resolution: :unresolved, flags: flags, candidate_ids: [id | _]}) do
    if "synonym_held_valid" in flags, do: id
  end

  defp unskipped_id(_statement), do: nil

  # Creates a new taxon, its new parent first; `visiting` guards cycles.
  defp create(ctx, ref, declared, placements, {:ok, ids, _created, _updates} = acc, visiting) do
    cond do
      Map.has_key?(ids, ref) ->
        {:ok, ids[ref], acc}

      ref in visiting ->
        {:ok, nil, acc}

      true ->
        parent_ref = placements[ref]

        parent =
          cond do
            chosen = chosen_parent(ctx.taxa[ref]) ->
              {:ok, chosen, acc}

            parent_ref == nil ->
              {:ok, nil, acc}

            Map.has_key?(ids, parent_ref) ->
              {:ok, ids[parent_ref], acc}

            new?(ctx, parent_ref) ->
              create(ctx, parent_ref, declared, placements, acc, [ref | visiting])

            true ->
              {:ok, nil, acc}
          end

        with {:ok, parent_id, {:ok, ids, created, updates}} <- parent,
             {:ok, taxon, flags} <- create_new_taxon(ctx.actor, declared[ref], parent_id) do
          s = ctx.taxa[ref]
          update = %{id: s.id, taxon_id: taxon.id, method: "created", flags: s.flags ++ flags}

          {:ok, taxon.id,
           {:ok, Map.put(ids, ref, taxon.id), [taxon.id | created], [update | updates]}}
        end
    end
  end

  @doc """
  The parent a curator chose for a taxon decided new
  (`Gallformers.Import.Queue`), from its statement; nil when none was.
  Only a name decided before deciding one new created its taxon still needs
  it, in a package waiting since.
  """
  @spec chosen_parent(map() | nil) :: integer() | nil
  def chosen_parent(%{detail: %{"chosen_parent_id" => id}}) when is_integer(id), do: id
  def chosen_parent(_statement), do: nil

  defp new?(ctx, ref) do
    case ctx.taxa[ref] do
      %{resolution: :new, taxon_id: nil, flags: flags} -> "skipped" not in flags
      _ -> false
    end
  end

  @doc """
  Creates a taxon the Source presents as new (a declared `taxa[]` entry)
  under `parent_id`. Without a parent, or where the tree refuses the parent
  (a rank inversion), it is created unplaced and flagged `"unplaced"`.
  """
  @spec create_new_taxon(Gallformers.Audit.Actor.t(), map(), integer() | nil) ::
          {:ok, Taxa.Taxon.t(), [String.t()]} | {:error, term()}
  def create_new_taxon(actor, declared, parent_id) do
    attrs = %{
      rank: declared["rank"],
      origin: :curated,
      name: declared["name_reading"] || declared["name_as_written"],
      sensu: declared["sensu"],
      parent_id: parent_id
    }

    case {parent_id, Taxa.create_taxon(actor, attrs)} do
      {nil, {:ok, taxon}} ->
        {:ok, taxon, ["unplaced"]}

      {_parent, {:ok, taxon}} ->
        {:ok, taxon, []}

      {parent, {:error, %Ecto.Changeset{errors: errors}}} when parent != nil ->
        if Keyword.has_key?(errors, :parent_id) do
          with {:ok, taxon} <- Taxa.create_taxon(actor, %{attrs | parent_id: nil}) do
            {:ok, taxon, ["unplaced"]}
          end
        else
          {:error, {declared["ref"], errors}}
        end

      {_parent, {:error, reason}} ->
        {:error, {declared["ref"], reason}}
    end
  end

  # -- acts --------------------------------------------------------------------

  defp write_all(ctx, diff, acts, refs) do
    Enum.reduce_while(acts, {:ok, [], []}, fn act, {:ok, outcomes, questions} ->
      with {:ok, outcome, key} <- write_act(ctx, diff, act, refs),
           {:ok, items} <- question_items(ctx, act, outcome, key, refs) do
        {:cont, {:ok, outcomes ++ [{act["id"], outcome}], questions ++ items}}
      else
        {:error, reason} -> {:halt, {:error, {act["id"], reason}}}
      end
    end)
  end

  # A recorded act that differs from the tree: a plant's is one
  # `:taxonomy_disagreement`, another's a question in the taxonomy queue
  # when the volume rule calls for one. One that agrees, about a taxon
  # created here, is accepted.
  defp question_items(_ctx, _act, %{fact_id: nil}, _key, _refs), do: {:ok, []}

  defp question_items(ctx, act, outcome, key, refs) do
    kind = act["kind"]

    if TaxonomyQueue.plant?(key) do
      case TaxonomyQueue.difference(kind, act["stance"], key, first_common_name: :agrees) do
        nil -> {:ok, []}
        reason -> {:ok, [disagreement_item(act, reason)]}
      end
    else
      case {Facts.get_attribution(outcome.fact_id, ctx.source.id),
            TaxonomyQueue.difference(kind, act["stance"], key)} do
        {nil, _difference} ->
          {:ok, []}

        {attribution, nil} ->
          accept_created(ctx, act, attribution, key, refs)

        {attribution, reason} ->
          differs(ctx, act, attribution, reason, key, refs)
      end
    end
  end

  # A statement that differs from the tree: asked, or accepted when a
  # reading fix's curator accepts it in the same step, or when it places a
  # taxon decided new before the parent the Source gives it was held (and
  # the tree takes it there: a refusal would stop the whole batch).
  defp differs(ctx, act, attribution, reason, key, refs) do
    if accepted_reading?(ctx, act) or places_created?(act, key, refs),
      do: accept(ctx, attribution),
      else: {:ok, List.wrap(TaxonomyQueue.question(attribution.id, reason, act["id"]))}
  end

  defp places_created?(%{"kind" => "placement", "stance" => "confirm"}, key, refs),
    do:
      key.taxon_id in refs.decided_new and Taxa.get_taxon!(key.taxon_id).parent_id == nil and
        Taxa.check_place(key.taxon_id, key.parent_id) == :ok

  defp places_created?(_act, _key, _refs), do: false

  # A reading fix the curator accepts in the same step (`reading_of.accept`,
  # matter `87a1`): what it states in place of a misread act is accepted,
  # so the tree follows it where it wins; not asked.
  defp accepted_reading?(ctx, act) do
    match?(%{"reading_of" => %{"accept" => true}}, ctx.batch.content["source"]) and
      not Map.has_key?(act, "unstated")
  end

  defp accept(ctx, attribution) do
    if attribution.accepted_at == nil and
         Facts.needs_acceptance?(attribution_kind(attribution), attribution.source_id) do
      with {:ok, _} <- Facts.accept(ctx.actor, attribution.id), do: {:ok, []}
    else
      {:ok, []}
    end
  end

  defp attribution_kind(attribution), do: Facts.get_fact!(attribution.fact_id).kind

  # A created taxon's name or placement as it was created with: accepted.
  defp accept_created(ctx, %{"kind" => kind, "stance" => "confirm"}, attribution, key, refs)
       when kind in ["name", "placement"] do
    if key.taxon_id in refs.created and attribution.accepted_at == nil and
         Facts.needs_acceptance?("taxon_" <> kind, attribution.source_id) do
      with {:ok, _} <- Facts.accept(ctx.actor, attribution.id), do: {:ok, []}
    else
      {:ok, []}
    end
  end

  defp accept_created(_ctx, _act, _attribution, _key, _refs), do: {:ok, []}

  defp write_act(ctx, diff, act, refs) do
    cond do
      Map.has_key?(ctx.drop, act["id"]) ->
        {:ok, Diff.unresolved("dropped by a curator: #{ctx.drop[act["id"]]}"), nil}

      original_combination?(ctx, act) ->
        {:ok, original_combination(act, refs), nil}

      true ->
        write_fact(ctx, diff, act, refs)
    end
  end

  # A name or placement act on the original description of a combination
  # the tree now holds as a synonym (the resolver flags its taxon
  # `"original_combination"`): history, not a claim on the taxon's current
  # name or place.
  defp original_combination?(ctx, %{"kind" => kind, "taxon" => ref})
       when kind in ["name", "placement"] do
    case ctx.taxa[ref] do
      %{flags: flags} -> "original_combination" in flags and "skipped" not in flags
      nil -> false
    end
  end

  defp original_combination?(_ctx, _act), do: false

  # The act as the batch's record of the original combination: the name as
  # the Source wrote it (and the parent it placed it under), and the
  # taxon it now is. No Fact.
  defp original_combination(act, refs) do
    written = fn ref -> declared_name(refs.declared[ref]) end

    history =
      %{
        "name" => written.(act["taxon"]),
        "parent" => act["kind"] == "placement" && written.(act["parent"]),
        "taxon_id" => refs.taxa[act["taxon"]]
      }
      |> Map.reject(fn {_k, v} -> v in [nil, false] end)

    %{
      fact_id: nil,
      resolution: :resolved,
      delta: nil,
      flags: ["original_combination"],
      detail: %{
        "original_combination" => history,
        "recorded" => "as the original combination: history, not a claim on the current name"
      },
      conflicts: []
    }
  end

  defp write_fact(ctx, diff, act, refs) do
    case key_and_extra(act, refs) do
      {:ok, kind, key, _extra} when is_map_key(act, "unstated") ->
        with {:ok, outcome} <- Diff.unstate(diff, %{kind: kind, key: key}),
             do: {:ok, outcome, key}

      {:ok, kind, key, extra} ->
        attribution =
          act
          |> Attributions.build(ctx.source.kind, ctx.batch.id, ctx.items, extra)
          |> Attributions.with_note(ctx.note)

        with {:ok, outcome} <-
               Diff.write(diff, %{kind: kind, key: key, attribution: attribution}) do
          {:ok, outcome, key}
        end

      {:skip, reason} ->
        {:ok, Diff.unresolved(reason), nil}
    end
  end

  defp key_and_extra(%{"kind" => "name"} = a, refs) do
    with {:ok, taxon_id} <- taxon(refs, a["taxon"]) do
      declared = refs.declared[a["taxon"]]

      authorship = get_in(a, ["authorship", "as_written"])

      # Sensu and authorship are part of the name Fact (`f923`): "(Ashmead,
      # 1881)" and "Ashmead, 1881" are two statements.
      {:ok, :name,
       %{
         taxon_id: taxon_id,
         name: declared_name(declared),
         rank: declared["rank"],
         sensu: declared["sensu"],
         authorship: authorship
       },
       %{authorship_as_written: authorship}
       |> Map.reject(fn {_k, v} -> is_nil(v) end)
       |> Map.put(:names, names(refs, [{a["taxon"], "taxon"}]))}
    end
  end

  defp key_and_extra(%{"kind" => "placement"} = a, refs) do
    with {:ok, taxon_id} <- taxon(refs, a["taxon"]),
         {:ok, parent_id} <- taxon(refs, a["parent"]) do
      {:ok, :placement, %{taxon_id: taxon_id, parent_id: parent_id},
       %{names: names(refs, [{a["taxon"], "taxon"}, {a["parent"], "parent"}])}}
    end
  end

  defp key_and_extra(%{"kind" => "synonymy"} = a, refs) do
    with {:ok, accepted_id} <- taxon(refs, a["accepted"]) do
      {:ok, :synonymy,
       %{name: declared_name(refs.declared[a["name"]]), accepted_taxon_id: accepted_id},
       %{names: names(refs, [{a["name"], "name"}, {a["accepted"], "accepted"}])}}
    end
  end

  defp key_and_extra(%{"kind" => "split"} = a, refs) do
    into = List.wrap(a["into"])

    with {:ok, taxon_id} <- taxon(refs, a["taxon"]),
         {:ok, into_ids} <- all_taxa(refs, into) do
      {:ok, :split, %{taxon_id: taxon_id, into_taxon_ids: into_ids},
       %{names: names(refs, [{a["taxon"], "taxon"} | Enum.map(into, &{&1, "into"})])}}
    end
  end

  defp key_and_extra(%{"kind" => "common_name"} = a, refs) do
    with {:ok, taxon_id} <- taxon(refs, a["taxon"]) do
      {:ok, :common_name, %{taxon_id: taxon_id, common_name: a["common_name"]},
       %{names: names(refs, [{a["taxon"], "taxon"}])}}
    end
  end

  defp key_and_extra(a, _refs), do: {:skip, "unknown act kind #{a["kind"]}"}

  defp all_taxa(refs, into) do
    Enum.reduce_while(into, {:ok, []}, fn ref, {:ok, ids} ->
      case taxon(refs, ref) do
        {:ok, id} -> {:cont, {:ok, ids ++ [id]}}
        skip -> {:halt, skip}
      end
    end)
  end

  defp taxon(refs, ref) do
    case Map.get(refs.taxa, ref) do
      id when is_integer(id) -> {:ok, id}
      _ -> {:skip, "taxon #{ref} is not resolved"}
    end
  end

  defp names(refs, roles) do
    Attributions.names(
      for {ref, role} <- roles, do: Attributions.name(refs.declared[ref], refs.taxa[ref], role)
    )
  end

  defp declared_name(nil), do: nil
  defp declared_name(declared), do: declared["name_reading"] || declared["name_as_written"]

  # -- a plant's disagreements ---------------------------------------------------

  defp disagreement_item(act, reason) do
    %{
      kind: :taxonomy_disagreement,
      statement_ref: act["id"],
      subject:
        act
        |> Map.take([
          "kind",
          "stance",
          "taxon",
          "parent",
          "name",
          "accepted",
          "into",
          "common_name"
        ])
        |> Map.put("status_as_written", act["status_as_written"])
        |> Map.reject(fn {_k, v} -> is_nil(v) end),
      proposal: %{},
      reason: reason
    }
  end

  defp statement_row({ref, outcome}) do
    %{
      kind: :act,
      ref: ref,
      resolution: outcome.resolution,
      method: nil,
      fact_id: outcome.fact_id,
      delta: outcome.delta,
      flags: outcome.flags,
      detail: outcome.detail
    }
  end
end
