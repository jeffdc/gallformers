defmodule GallformersWeb.ReviewSourceTextTest do
  @moduledoc """
  The Source in context on the review pages (matter `d213`, Task 22): a
  quote (`review_quote/1`), its own words or its table row, with the
  passage around it; the passage (`review_passage/1`), its pages, headings
  and tables, the quoted words marked; and the reader panel
  (`review_reader/1`), the whole text, one quote marked at a time and what
  the find box matches.
  """
  use GallformersWeb.ConnCase, async: true
  import Phoenix.LiveViewTest

  alias GallformersWeb.ReviewComponents

  defp query(html, selector), do: html |> LazyHTML.from_fragment() |> LazyHTML.query(selector)
  defp has?(html, selector), do: html |> query(selector) |> Enum.any?()
  defp count(html, selector), do: html |> query(selector) |> Enum.count()
  defp text(html, selector), do: html |> query(selector) |> LazyHTML.text()

  defp texts(html, selector),
    do: html |> query(selector) |> Enum.map(&String.trim(LazyHTML.text(&1)))

  defp block(ref, kind, page, text),
    do: %{ref: ref, kind: kind, page: page, text: text, rows: nil}

  defp entry do
    [
      block("#/texts/1", :heading, 120, "Andricus foliatus n. sp."),
      block("#/texts/2", :text, 120, "Gall on the twigs of the black oak."),
      block("#/texts/3", :text, 121, "Collected in Virginia."),
      block("#/texts/4", :heading, 121, "Andricus pattoni n. sp."),
      block("#/texts/5", :text, 121, "On the black oak too.")
    ]
  end

  defp row(texts, opts \\ []) do
    %{
      heading?: Keyword.get(opts, :heading?, false),
      cells: Enum.map(texts, &%{text: &1, span: Keyword.get(opts, :span, 1)})
    }
  end

  defp table do
    rows = [
      row(["Species", "Host"], heading?: true),
      row(["A. foo", "Q. alba"]),
      row(["A. bar", "Q. phellos"]),
      row(["Reared by us"], span: 2)
    ]

    %{
      ref: "#/tables/0",
      kind: :table,
      page: 122,
      text: "Species | Host\nA. foo | Q. alba\nA. bar | Q. phellos\nReared by us",
      rows: rows
    }
  end

  defp table_entry, do: [block("#/texts/6", :caption, 122, "Table 1. Pairs."), table()]

  defp cite(blocks, refs), do: Enum.map(blocks, &Map.put(&1, :cited?, &1.ref in refs))
  defp cited_entry, do: entry() |> Enum.take(3) |> cite(["#/texts/2"])

  defp marks(html, selector), do: texts(html, "#{selector} mark")

  describe "review_passage" do
    test "the entry's blocks in order, headings as headings, the quoted words marked" do
      html =
        render_component(&ReviewComponents.review_passage/1,
          blocks: cited_entry(),
          quote: "the twigs"
        )

      assert count(html, "[data-cited]") == 1
      assert text(html, "[data-cited]") =~ "Gall on the twigs of the black oak."
      assert marks(html, "[data-cited]") == ["the twigs"]
      assert count(html, "mark") == 1
      assert text(html, "h3[data-heading]") =~ "Andricus foliatus n. sp."

      blocks = html |> query("[data-role=block]") |> Enum.map(&LazyHTML.text/1)
      assert length(blocks) == 3
      assert Enum.at(blocks, 0) =~ "Andricus foliatus"
      assert Enum.at(blocks, 2) =~ "Collected in Virginia."
    end

    test "marks the whole block for a quote of all of it, or one it doesn't hold" do
      for quote <- [nil, "words the text doesn't have"] do
        html =
          render_component(&ReviewComponents.review_passage/1,
            blocks: cited_entry(),
            quote: quote
          )

        assert marks(html, "[data-cited]") == ["Gall on the twigs of the black oak."]
      end
    end

    test "gives the page where it changes" do
      html = render_component(&ReviewComponents.review_passage/1, blocks: cited_entry())
      assert texts(html, "[data-role=page]") == ["p. 120", "p. 121"]
    end

    test "a block without a page gives none" do
      html =
        render_component(&ReviewComponents.review_passage/1,
          blocks: cite([block("#/texts/1", :text, nil, "Text")], ["#/texts/1"])
        )

      refute has?(html, "[data-role=page]")
    end

    test "a table is a table: caption, column headings, spanning cells, the quoted row marked" do
      html =
        render_component(&ReviewComponents.review_passage/1,
          blocks: cite(table_entry(), ["#/tables/0"]),
          quote: "A. bar | Q. phellos"
        )

      assert text(html, "[data-role=block]") =~ "Table 1. Pairs."
      assert texts(html, "table thead th") == ["Species", "Host"]
      assert count(html, "table tbody tr") == 3
      assert text(html, "tr[data-quoted]") =~ "A. bar"
      assert marks(html, "table") == ["A. bar", "Q. phellos"]
      assert has?(html, "td[colspan='2']")
      refute html =~ " | "
    end

    test "says when the Source's text doesn't hold the passage" do
      html = render_component(&ReviewComponents.review_passage/1, blocks: [])
      assert html =~ "The passage isn’t in the Source’s text."
    end
  end

  describe "review_quote" do
    defp quote_html(opts), do: render_component(&ReviewComponents.review_quote/1, opts)

    test "a text's words, in quotation marks, with their page in the margin" do
      html =
        quote_html(
          text: "the twigs of the black oak",
          where: "Andricus foliatus",
          excerpt: cite([Enum.at(entry(), 1)], ["#/texts/2"])
        )

      assert text(html, "[data-role=excerpt] blockquote") =~ "“the twigs of the black oak”"
      refute text(html, "[data-role=excerpt]") =~ "Gall on"
      assert texts(html, "[data-role=page]") == ["p. 120"]
      assert html =~ "Andricus foliatus"
    end

    test "a table's row is shown under its caption and column headings, the other rows left out" do
      html =
        quote_html(text: "A. bar | Q. phellos", excerpt: cite(table_entry(), ["#/tables/0"]))

      assert text(html, "[data-role=excerpt]") =~ "Table 1. Pairs."
      assert texts(html, "thead th") == ["Species", "Host"]
      assert count(html, "tbody tr") == 1
      assert text(html, "tbody tr") =~ "Q. phellos"
      assert texts(html, "[data-role=page]") == ["p. 122"]
      refute html =~ " | "
    end

    test "words not in the text, or with no text to look in, are shown as given" do
      for excerpt <- [cite(table_entry(), ["#/tables/0"]), []] do
        html = quote_html(text: "C. baz | Q. rubra", excerpt: excerpt)
        assert text(html, "[data-role=excerpt]") =~ "“C. baz | Q. rubra”"
        refute has?(html, "table")
      end
    end

    test "a quote of a whole item says so" do
      assert quote_html(text: nil) =~ "The whole passage"
    end

    test "puts the passage behind Show the passage, which takes the excerpt's place" do
      html = quote_html(text: "the black oak", passage: cited_entry())

      assert has?(html, "button[data-role=show-passage][aria-expanded=false]")
      assert text(html, "[data-role=show-passage]") =~ "Show the passage"
      assert marks(html, "[data-role=passage] [data-cited]") == ["the black oak"]

      open = quote_html(text: "the black oak", passage: cited_entry(), passage_open: true)
      assert has?(open, "button[aria-expanded=true]")
    end

    test "loads the passage on request where the page asks for that" do
      html = quote_html(text: "x", on_passage: "load", passage_key: "1|a")
      assert has?(html, "button[phx-click=load][phx-value-key='1|a']")
      refute has?(html, "[data-role=passage]")
    end

    test "has no passage control without one, and no way into the Source without on_read" do
      html = quote_html(text: "the black oak")
      refute has?(html, "[data-role=passage]")
      refute has?(html, "button")
    end

    test "Look at it in the Source opens the reader on this quote" do
      quote = [text: "the black oak", on_read: "open", item_id: 7, ref: "#/texts/2"]
      html = quote_html([excerpt: cite([Enum.at(entry(), 1)], ["#/texts/2"])] ++ quote)
      assert text(html, "[data-role=look]") =~ "Look at it in the Source"
      [click] = html |> query("[data-role=look]") |> LazyHTML.attribute("phx-click")

      assert ["push", %{"event" => "open", "value" => value}] =
               click |> Jason.decode!() |> List.last()

      assert value == %{"item" => 7, "ref" => "#/texts/2", "text" => "the black oak"}

      # An item the reader leaves out (a page header) has no place to open at.
      refute has?(quote_html([excerpt: []] ++ quote), "[data-role=look]")
    end
  end

  describe "review_reader" do
    @quotes [
      %{item: "#/texts/2", text: "the twigs"},
      %{item: "#/texts/5", text: "On the black oak"},
      %{item: "#/tables/0", text: "A. foo | Q. alba"}
    ]

    defp reader(opts) do
      render_component(
        &ReviewComponents.review_reader/1,
        Keyword.merge(
          [
            id: "reader",
            title: "Ashmead 1897",
            question: "Which plant does Ashmead 1897 mean by “the black oak”?",
            blocks: entry() ++ table_entry(),
            quotes: @quotes,
            at: 0,
            find: "",
            on_find: "reader_find",
            on_quote: "reader_quote",
            on_close: "reader_close"
          ],
          opts
        )
      )
    end

    test "the whole text with one quote marked, pages and headings" do
      html = reader([])

      assert has?(html, "aside#reader[aria-label]")
      assert text(html, "#reader [data-role=title]") =~ "Ashmead 1897"
      assert text(html, "#reader [data-role=question]") =~ "the black oak"
      assert count(html, "#reader-body [data-role=block]") == 7
      assert count(html, "#reader-body [data-cited]") == 1
      assert marks(html, "#reader-body") == ["the twigs"]
      assert count(html, "#reader-body [data-heading]") == 2
      assert texts(html, "#reader-body [data-role=page]") == ["p. 120", "p. 121", "p. 122"]
      assert has?(html, "#reader-body[phx-hook=SourceReader]")
    end

    test "steps from one quote to the next, a table's quote its row" do
      first = reader([])
      assert text(first, "#reader-quotes") =~ "Quote 1 of 3"
      assert text(first, "#reader-quotes button[disabled]") =~ "Previous"
      assert has?(first, "#reader-quotes button[phx-click=reader_quote][phx-value-at='1']")

      last = reader(at: 2)
      assert text(last, "#reader-quotes") =~ "Quote 3 of 3"
      assert marks(last, "#reader-body") == ["A. foo", "Q. alba"]
      assert has?(last, "#reader-quotes button[phx-click=reader_quote][phx-value-at='1']")

      # The hook scrolls when this changes, two quotes of one block included.
      assert query(first, "#reader-body") |> LazyHTML.attribute("data-cited") !=
               query(last, "#reader-body") |> LazyHTML.attribute("data-cited")
    end

    test "one quote has nothing to step to; none marks nothing" do
      refute has?(reader(quotes: Enum.take(@quotes, 1)), "#reader-quotes")

      none = reader(quotes: [])
      refute has?(none, "#reader-quotes")
      refute has?(none, "#reader-body mark")
      refute has?(none, "#reader-body [data-cited]")
    end

    test "the find box marks every match, ignoring case, and counts the passages" do
      html = reader(find: "BLACK oak")

      # The matches alone, so the quote's mark isn't taken for one.
      assert marks(html, "#reader-body") == ["black oak", "black oak"]
      assert text(html, "#reader-hits") =~ "2 passages"
      assert has?(html, "#reader-find input[name=find][value='BLACK oak']")
      assert has?(html, "#reader-find[phx-change=reader_find]")
    end

    test "the find box looks in a table's cells" do
      html = reader(find: "phellos")
      assert marks(html, "#reader-body table") == ["phellos"]
      assert text(html, "#reader-hits") =~ "1 passage"
      assert text(reader(find: "bar | Q"), "#reader-hits") =~ "No passage"
    end

    test "a find with no match says so; text with markup characters stays text" do
      html = reader(find: "<b>", blocks: [block("#/texts/9", :text, 1, "a <b> c")])

      assert text(html, "#reader-body mark") == "<b>"
      assert text(html, "#reader-hits") =~ "1 passage"
      refute text(html, "#reader-hits") =~ "passages"
      assert text(reader(find: "white oak"), "#reader-hits") =~ "No passage"
    end

    test "Back to the question sends on_close" do
      html = reader([])
      assert text(html, "[data-role=close]") =~ "Back to the question"
      [click] = html |> query("[data-role=close]") |> LazyHTML.attribute("phx-click")
      assert click =~ "reader_close"
    end
  end
end
