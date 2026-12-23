defmodule Gallformers.Import.PassagesTest do
  @moduledoc """
  The Source in context (`d213` Task 13): a quote's entry, heading to
  heading with the page furniture dropped; several quotes' passage; and the
  whole text for the reader panel, read from a package's `document.json`.
  """
  use ExUnit.Case, async: true

  alias Gallformers.Import.Passages

  # A Source in Ashmead's shape: front matter, a genus heading straight
  # above a species heading, an entry running over a page break (footer and
  # headers between), an empty block, and an entry under a `title`.
  defp document do
    texts = [
      text(0, "Front matter, before any heading.", "text", 1),
      text(1, "Genus ANDRICUS, Hartig.", "section_header", 1),
      text(2, "1. ANDRICUS FOO, new species.", "section_header", 1),
      text(3, "Gall.—A round gall on the twigs of the black oak.", "text", 1),
      text(4, "113", "page_footer", 1),
      text(5, "114", "page_header", 2),
      text(6, "CYNIPIDOUS GALLS—ASHMEAD.", "page_header", 2),
      text(7, "Type.—No. 1, U.S.N.M.", "text", 2),
      text(8, "  ", "text", 2),
      text(9, "-", "text", 2),
      text(10, "2. ANDRICUS BAR, new species.", "section_header", 2),
      text(11, "Gall.—A flat gall.", "text", 2),
      text(12, "Genus CYNIPS", "title", 3),
      text(13, "Gall.—A Cynips gall.", "text", 3)
    ]

    %{
      "schema_name" => "DoclingDocument",
      "body" => %{
        "self_ref" => "#/body",
        "children" => Enum.map(texts, &%{"$ref" => &1["self_ref"]})
      },
      "texts" => texts
    }
  end

  defp text(i, text, label, page) do
    %{
      "self_ref" => "#/texts/#{i}",
      "label" => label,
      "text" => text,
      "prov" => [%{"page_no" => page}]
    }
  end

  defp refs(blocks), do: Enum.map(blocks, & &1.ref)

  describe "entry/2" do
    test "runs from the nearest heading to the next, over a page break, furniture dropped" do
      assert Passages.entry(document(), "#/texts/3") == [
               %{
                 ref: "#/texts/2",
                 text: "1. ANDRICUS FOO, new species.",
                 page: 1,
                 kind: :heading,
                 rows: nil
               },
               %{
                 ref: "#/texts/3",
                 text: "Gall.—A round gall on the twigs of the black oak.",
                 page: 1,
                 kind: :text,
                 rows: nil
               },
               %{ref: "#/texts/7", text: "Type.—No. 1, U.S.N.M.", page: 2, kind: :text, rows: nil}
             ]
    end

    test "the species heading under a genus heading starts the entry, not the genus" do
      assert refs(Passages.entry(document(), "#/texts/7")) == ~w(#/texts/2 #/texts/3 #/texts/7)
      # A heading is its own entry's start.
      assert refs(Passages.entry(document(), "#/texts/2")) == ~w(#/texts/2 #/texts/3 #/texts/7)
      # The genus heading, with nothing but a heading after it, stands alone.
      assert refs(Passages.entry(document(), "#/texts/1")) == ~w(#/texts/1)
    end

    test "an item before any heading runs from the start" do
      assert [%{ref: "#/texts/0", page: 1, kind: :text}] =
               Passages.entry(document(), "#/texts/0")
    end

    test "a title is a heading too" do
      assert refs(Passages.entry(document(), "#/texts/13")) == ~w(#/texts/12 #/texts/13)
    end

    test "a reference the document doesn't hold has no entry" do
      assert Passages.entry(document(), "#/texts/99") == []
      assert Passages.entry(document(), "nonsense") == []
    end
  end

  describe "passage/2" do
    test "is the entries of several quotes in document order, the cited blocks marked" do
      passage = Passages.passage(document(), ["#/texts/11", "#/texts/3"])

      assert Enum.map(passage, &{&1.ref, &1.cited?}) == [
               {"#/texts/2", false},
               {"#/texts/3", true},
               {"#/texts/7", false},
               {"#/texts/10", false},
               {"#/texts/11", true}
             ]
    end

    test "quotes in one entry give it once" do
      passage = Passages.passage(document(), ["#/texts/7", "#/texts/3", "#/texts/3"])

      assert Enum.map(passage, &{&1.ref, &1.cited?}) == [
               {"#/texts/2", false},
               {"#/texts/3", true},
               {"#/texts/7", true}
             ]
    end

    test "references the document doesn't hold are left out" do
      assert Passages.passage(document(), ["#/texts/99"]) == []
    end
  end

  describe "blocks/1" do
    test "is the whole text in order, the furniture and empty blocks dropped" do
      blocks = Passages.blocks(document())

      assert refs(blocks) == ~w(#/texts/0 #/texts/1 #/texts/2 #/texts/3 #/texts/7
                                #/texts/10 #/texts/11 #/texts/12 #/texts/13)

      assert Enum.filter(blocks, &(&1.kind == :heading)) |> refs() ==
               ~w(#/texts/1 #/texts/2 #/texts/10 #/texts/12)
    end
  end

  # A table whose caption the document lists after it, as Docling does:
  # a heading row, a row, and a cell spanning the table.
  defp with_table do
    cell = fn text, row, col, span, head ->
      %{
        "text" => text,
        "start_row_offset_idx" => row,
        "start_col_offset_idx" => col,
        "end_col_offset_idx" => col + span,
        "column_header" => head
      }
    end

    wide = cell.("Reared by us", 2, 0, 2, false)

    table = %{
      "self_ref" => "#/tables/0",
      "label" => "table",
      "prov" => [%{"page_no" => 3}],
      "captions" => [%{"$ref" => "#/texts/14"}],
      "children" => [%{"$ref" => "#/texts/14"}],
      "data" => %{
        "grid" => [
          [cell.("Species", 0, 0, 1, true), cell.("Host", 0, 1, 1, true)],
          [cell.("A. foo", 1, 0, 1, false), cell.("Q. alba", 1, 1, 1, false)],
          [wide, wide]
        ]
      }
    }

    document()
    |> Map.put("tables", [table])
    |> update_in(["texts"], &(&1 ++ [text(14, "Table 1. Pairs.", "caption", 3)]))
    |> update_in(["body", "children"], &(&1 ++ [%{"$ref" => "#/tables/0"}]))
  end

  describe "tables" do
    test "a table keeps its rows, its caption put above it" do
      assert [_heading, _text, caption, table] = Passages.entry(with_table(), "#/tables/0")
      assert %{ref: "#/texts/14", kind: :caption, text: "Table 1. Pairs.", rows: nil} = caption

      assert table == %{
               ref: "#/tables/0",
               text: "Species | Host\nA. foo | Q. alba\nReared by us",
               page: 3,
               kind: :table,
               rows: [
                 %{
                   heading?: true,
                   cells: [%{text: "Species", span: 1}, %{text: "Host", span: 1}]
                 },
                 %{
                   heading?: false,
                   cells: [%{text: "A. foo", span: 1}, %{text: "Q. alba", span: 1}]
                 },
                 %{heading?: false, cells: [%{text: "Reared by us", span: 2}]}
               ]
             }
    end
  end

  describe "around/2" do
    test "gives each quoted item on its own, a table with its caption, and its passage" do
      around = Passages.around(with_table(), ["#/tables/0", "#/texts/3", "#/texts/99"])

      assert around |> Map.keys() |> Enum.sort() == ["#/tables/0", "#/texts/3"]
      assert refs(around["#/tables/0"].excerpt) == ["#/texts/14", "#/tables/0"]
      assert Enum.map(around["#/tables/0"].excerpt, & &1.cited?) == [false, true]
      assert refs(around["#/texts/3"].excerpt) == ["#/texts/3"]

      assert around["#/texts/3"].passage == Passages.passage(with_table(), ["#/texts/3"])
    end

    test "a quoted item that isn't shown (a page header) has no excerpt" do
      assert Passages.around(document(), ["#/texts/5"])["#/texts/5"].excerpt == []
    end
  end

  describe "quoted/2" do
    defp block(text), do: %{text: text, rows: nil}

    test "cuts a text at the quote, as the validator matches it" do
      assert Passages.quoted(block("On the twigs of the black oak."), "twigs of the  black") ==
               {:text, {"On the ", "twigs of the black", " oak."}}

      # A word broken over a line is found whole.
      assert Passages.quoted(block("a glob-\nular gall"), "globular") ==
               {:text, {"a ", "glob-\nular", " gall"}}
    end

    test "gives the rows of a table the quote is from" do
      table = with_table() |> Passages.blocks() |> Enum.find(&(&1.kind == :table))

      assert Passages.quoted(table, "A. foo | Q. alba") == {:rows, [1]}
      assert Passages.quoted(table, "Q. alba") == {:rows, [1]}
      assert Passages.quoted(table, "A. foo | Q. alba Reared by us") == {:rows, [1, 2]}
    end

    test "counts a line break inside a cell as part of its row" do
      row = fn texts -> %{heading?: false, cells: Enum.map(texts, &%{text: &1, span: 1})} end

      rows = [
        row.(["Species", "Host"]),
        row.(["A.\nfoo", "Q. alba"]),
        row.(["A. bar", "Q. phellos"])
      ]

      table = %{text: "Species | Host\nA.\nfoo | Q. alba\nA. bar | Q. phellos", rows: rows}

      assert Passages.quoted(table, "A. bar | Q. phellos") == {:rows, [2]}
    end

    test "is everything for a quote of the whole item, and :error for one not there" do
      assert Passages.quoted(block("Text"), nil) == :all
      assert Passages.quoted(block("Text"), "other words") == :error
    end
  end
end
