# Coding standards

The conventions Gallformers code follows beyond what `mix format` and Credo enforce. The architectural rules, with their checks, are in [docs/architecture/README.md](docs/architecture/README.md#rules); every check that exists is listed there. How the UI looks is the [design system](DESIGN.md)'s.

## Documentation

Public functions have `@doc` and `@spec`; nothing checks that they do, but Dialyzer checks the specs that exist. Context, controller and LiveView modules have a `@moduledoc`; infrastructure modules (Application, Repo, generated code) use `@moduledoc false`. Credo's `ModuleDoc` check doesn't run: `.credo.exs` lists it under `disabled`, which overrides its entry in `enabled`.

## Contexts and Ecto

- **Contexts own domains, not tables.** Gall logic belongs in `Catalog`, taxonomy in `Taxa`; the gall system knows taxa only by ID and through `Taxa`'s API. Which context owns which tables is in [docs/architecture/README.md](docs/architecture/README.md).
- **Return structs, not maps.** A map loses preloading; transform at the boundary (controller or view).
- **Preload, don't hand-join.** The associations exist; use them.
- **Count your queries.** Know the query count before and after a change.
- **Don't cast user input and programmatic fields together.** Cast what the user sends, then set the rest with `put_change/3`.
- **Durable, retryable or scheduled work runs on `Oban`** (dashboard `/admin/jobs`; [decision D3](docs/architecture/decisions.md)); a plain `GenServer` or `Process.send_after/3` only where persistence and retries don't matter.

Stop and discuss when you see:

| Pattern | Problem |
|---|---|
| `Enum.map(items, &get_x(&1.id))` | N+1: batch or preload |
| `from(x in "table_name", ...)` | No schema: use the association |
| A function returning a map with `:id` | Loses preloading |
| Both `get_x/1` and `get_x_batch/1` | Preloads should unify them |
| A manual join on a junction table | The association likely exists |

Every S3 call goes through `Gallformers.Storage.S3.request/1`, never `ExAws.request/1`. Tests set `s3_enabled: false`, and the wrapper then returns `{:ok, %{body: %{contents: [], is_truncated: false}}}`, which satisfies both list and write operations.

Admin pages see others' changes through Phoenix PubSub (`Gallformers.PubSub`): the context broadcasts after a successful write, and the LiveView subscribes once connected. `Gallformers.Glossaries` and `GallformersWeb.Admin.GlossaryLive.Index` show the pattern; the topics are listed in the architecture README.

## Schemas and forms

A schema that opts into the `Gallformers.SchemaFields` behaviour is the one source of its required fields: `required_fields/0` (and the optional `required_associations/0`) feed its changeset's `validate_required`, the form's required markers and the data audit.

```elixir
@behaviour Gallformers.SchemaFields
@required_fields [:word, :definition, :urls]

@impl Gallformers.SchemaFields
def required_fields, do: @required_fields
```

Forms use `to_form/2` and the `<.input>` component. Give `<.input>` the `schema` attribute and it marks the field required from the schema (an explicit `required` wins): `<.input field={@form[:word]} schema={Glossary} label="Word" />`. A `class` on `<.input>` replaces its default styles rather than adding to them. `mix audit.schema_fields` reports rows that break a schema's required fields.

## LiveView

Start with a function component; make a LiveComponent only for state or event handling of its own. Check the [component catalog](docs/design-system/components.md) before adding either.

**A LiveComponent that manages its own inputs must not sit inside a `<.form phx-change=...>`.** The form's change event fires for every input inside it, the component's included, and form recovery resets those inputs to their server-rendered values. The symptoms: checkboxes snap back, toggles lag one step behind, and `validate` events arrive with `"_target" => ["undefined"]`. Keep the component outside the form; if it must sit inside the form's layout, wrap it in a div with the `IsolateChanges` hook, which stops its change and input events from reaching the form (`GallformersWeb.Admin.TaxonomyLive.RangeEditor` does this):

```heex
<div id="my-component-isolated" phx-hook="IsolateChanges">
  <.live_component module={MyStatefulComponent} id="my-component" />
</div>
```

**Shells.** A LiveView template begins with `<Layouts.app flash={@flash}>` on public pages or `<Layouts.admin flash={@flash} current_user={@current_user}>` on admin pages. The shells render `<.flash_group>`; never call it from a template. What each shell holds: [the component catalog](docs/design-system/components/shell-and-page.md#shell).

## JavaScript

Hooks live one per file in `assets/js/hooks/<name>.js`, with a Vitest test beside it (`<name>.test.js`), and are imported and registered in `assets/js/app.js`. An element with `phx-hook` has a unique `id`, and a hook that manages its own DOM also sets `phx-update="ignore"`.

No `<script>` tags and no inline `on*=` handlers; the Content-Security-Policy blocks both. The one exception is the theme-init script in `root.html.heex`, which must run before the page paints: the CSP in the router allows it by its hash, so changing the script means updating the hash, and `content_security_policy_test.exs` gives the new one. No external scripts or stylesheets; vendor code goes in `assets/vendor/` and is imported into `app.js` or `app.css`.

## Styling and icons

Style with the design system's token utilities, never Tailwind's palette, type scale or `@apply`; the tokens and the rules for using them are in [DESIGN.md](DESIGN.md) and its full text, [.impeccable/design-full.md](.impeccable/design-full.md), and its conformance test holds them.

Icons go through `<.icon>`: Phosphor icons with the `ph-` prefix, the domain icons with `gf-`. Never inline an SVG for an icon. To use a Phosphor icon for the first time, check `assets/vendor/phosphor/`, and if it isn't there:

1. Download it: `curl -o assets/vendor/phosphor/detective.svg https://raw.githubusercontent.com/phosphor-icons/core/main/assets/regular/detective.svg`
2. Rebuild the assets: `mix assets.build`
3. Restart the server; live reload doesn't pick up new icons.

## Testing

- **Green means deployable.** When the suite passes, the site works. A bug that reaches production gets the test that would have caught it.
- **Test behaviour, not implementation.** A test says what the system does; one that breaks when internals are refactored is coupled to the wrong thing.
- **Every layer earns its own tests.** A changeset is tested before the context function that uses it, the context function before the LiveView, a hook in Vitest before any browser test. LiveView tests check the database after a write, not only the flash.
- **Test the boring input.** Every boundary (changesets, form and API params, hook payloads) is tested for whitespace, empty strings, nil, missing keys and maximum lengths.
- **Tests make their own data.** Fixture modules in `test/support/` (`*_fixtures.ex`, one per context, imported by the test files that need them) write through the context's public functions as `Gallformers.DataCase.test_actor/0`. Seed rows may be used but never by a hard-coded ID; look them up. `test/support/fixtures/` holds data files and the catalog migration's curated decisions, not fixture modules.

**Mocks.** Needing a mock means the code is too coupled: extract a behaviour, pass the dependency in, or separate the pure logic from the side effect. External systems are the exception, stubbed behind a behaviour: WCVP (`Gallformers.Wcvp.LookupStub`), S3 (disabled in test config) and the private bucket (`Gallformers.Storage.PrivateStub`). Never mock Repo, Ecto queries or context functions, never patch at runtime (Mox, `:meck`), and never write a stub that passes where the real system would fail.

**Async.** Use `async: true` when a test touches only rows in its own sandbox. Use `async: false` when it changes global state (`:persistent_term`, the application environment, an ETS cache), listens on a PubSub topic other tests' writes reach, or inserts rows the database allows only once, such as the Catalog vocabularies, the Gallformers Source or Sources with unique titles: concurrent sandbox transactions inserting the same unique value wait on each other. Say why in the module's doc.

**Site settings.** A test that needs a setting puts it straight into the cache, `:persistent_term.put({Gallformers.SiteSettings, :cache}, %{"read_only" => true})`, in an `async: false` module; `DataCase` empties the cache before and after every sync test. Don't call `SiteSettings.set/2`: its PubSub broadcast is applied to the cache later by the SiteSettings process and can write the value back into a later test. Only tests of `SiteSettings` itself, or of UI that calls `set/2`, use it.

Browser (E2E) tests are in the [README](README.md#e2e-tests).
