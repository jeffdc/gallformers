# Keep visitors' IP addresses and user agents out of the logs

Status: on hold (Jeff, 2026-12-18). Research done; two decisions open (below). Nothing changed in any repository yet.

## The problem

The privacy page (`lib/gallformers_web/controllers/privacy_html/show.html.heex:53`) promises "IP Addresses: Never stored or logged" and "User Agents: Not stored in full". Production breaks both on every request.

- `config/runtime.exs:71` sets the default handler's formatter to `LoggerJSON.Formatters.Basic.new(metadata: :all)`, and `config/runtime.exs:186` gives the file handler (`/data/logs/app.log`, 50 MB × 20 files, up to 1 GB, kept across restarts) the same formatter.
- `lib/gallformers/application.ex:43` attaches `LoggerJSON.Plug` to `[:phoenix, :endpoint, :stop]`, so every request is logged at `:info` with the request's `conn` in its metadata.
- `Basic` turns any `conn` in an event's metadata into a `request` block: `request.connection` (`protocol`, `method`, `path`, `status`) and `request.client` (`ip`, `user_agent`). The IP is the first entry of `x-forwarded-for` if present, otherwise `conn.remote_ip`, which `put_client_ip` in `lib/gallformers_web/endpoint.ex` sets from Fly's `fly-client-ip`. Either way it is the visitor's address.
- Bandit also logs every 5xx crash with the `conn` (and the plug) in its metadata, so crash lines carry the same block.

So every request line and every crash line in Fly's log stream and in `app.log` holds the visitor's IP address and full user agent. The rotated `app.log*` files on the `gallformers_data` volume hold up to 1 GB of them now.

Oak Compendium found the crash-line half of this on 2026-11-28 (oaks commit 7b85c27, "Keep visitors' IP addresses and paths out of crash logs and analytics"). Gallformers' exposure is larger, because oaks doesn't log each request through `LoggerJSON.Plug`; Gallformers does.

## Research

### Oak Compendium's fix

`OaksWeb.LogFormatter` (`~/dev/oaks/lib/oaks_web/log_formatter.ex`, about 10 lines of code) wraps `Basic`: `new/1` returns `{__MODULE__, Basic.new(opts)}`, and `format/2` drops `:conn` from the event's metadata before calling `Basic.format/2`. It is wired in oaks' `config/runtime.exs` as `formatter: OaksWeb.LogFormatter.new(metadata: :all)`. Its test (`~/dev/oaks/test/oaks_web/log_formatter_test.exs`) formats a Bandit-shaped crash event with `x-forwarded-for` and `user-agent` headers and checks the line keeps its message and `request_id` but has no `request` key, IP, user agent or path; a second test shows plain `Basic` would log them.

### It works for Gallformers' request lines too

Dropping `conn` doesn't empty Gallformers' request lines. `LoggerJSON.Plug` (logger_json 7.0.4) writes the method, path, status and duration into the message itself (`GET /species/123 [Sent 200 in 4ms]`) and adds `duration_us` to the metadata, so with the `conn` gone a request line keeps its method, path, status, duration and `request_id`. It loses the `request` block: IP, user agent and protocol.

### Nothing else in a line carries the IP

- `Basic` never prints `crash_reason` (it's in logger_json's ignored metadata keys), so a crash line's stack trace comes only through its message.
- The LiveView socket's `connect_info` is only the session (no `peer_data` or `x_headers`), so LiveView crash reports don't carry the peer address.
- `config :phoenix, :logger, false` (`config/prod.exs`) turns off Phoenix's own request log in production, so `LoggerJSON.Plug` is the only request logger.
- Nothing calls `Logger.metadata` with an IP. `conn.remote_ip` is also read by the analytics plug (hashed daily, as the privacy page says) and the rate limiter (in memory); neither logs it.

### Paths

Request paths stay in the log. Gallformers has no secret path segments (the only parameterized segment that might look like one is `/place/:code`, a place code), and Auth0's callback carries its `code` in the query string, which neither `LoggerJSON.Plug` nor `Basic` logs. Oaks' second fix (commit ac52373, `Endpoint.log_level/1`, which skips the request log for `/users/setup/<token>`) has nothing to protect in Gallformers. If a secret path ever appears, `LoggerJSON.Plug.attach/3` takes a `{m, f, a}` level that can return `false` for it, as oaks' `Plug.Telemetry` option does.

### Heartwood: not shared

Sharing the formatter through heartwood was considered and dropped (Jeff, 2026-12-18). `heartwood_guardrails` is a dev/test-only dependency (`runtime: false`), so it would need a third, runtime package (a Mix project, CI and Dialyzer jobs, a CI area, a README contract, a changelog and a release) for a 10-line function that only changes when LoggerJSON does. Gallformers keeps its own copy. It would be worth revisiting if heartwood ever gains other runtime code that isn't UI, such as a shared plug.

### What would be lost

The log is what incidents have been diagnosed from. `docs/incidents/20260402-mem-spike-down-alert.md` (on taxogall) counted "2,772 requests in 10 min from 2,232 unique IPs, rotating Chrome UAs + Amazonbot" and "74 from meta-externalagent" from `app.log`. With the `conn` dropped, a bot burst shows only as request volume, paths and timing: no unique-client counts and no user agents.

### Stale docs

- On `main`, CODING_STANDARDS.md's "Application Logging" section says request metadata is "nested under `conn` and `client` keys", its `jq` examples select `.conn` and `.duration_ms` (the real shape is `request.connection`, `request.client` and `metadata.duration_us`), and it says the formatter is configured in `config/prod.exs` (it's `config/runtime.exs`).
- On `taxogall` that section is gone; `runbooks/fly-operations.md` ("Application logging") describes the current shape correctly, including `request.client` (`ip`, `user_agent`), and its `jq` examples select `.request`.
- The comment at `lib/gallformers_web/endpoint.ex:48` says `put_client_ip` exists so `LoggerJSON.Plug` sees the real client IP.

## Open decisions

1. **What a log line keeps.**
   - (a) Nothing from the `conn`, as oaks does. Recommended: it matches the privacy page exactly and is the smallest change. Bot bursts show only as volume, paths and timing.
   - (b) Drop the IP and full user agent, but add the browser family, device type and is-bot flag analytics already extracts. This matches what the privacy page says is kept and keeps most of the bot signal, at the cost of more code in the formatter.
   - (c) Also log analytics' daily-salted visitor hash, to count unique clients per day. It matches the analytics promise, but it puts a per-visitor ID into a log kept up to 1 GB, which the privacy page doesn't mention.
2. **Which branch.** `main` takes only hotfixes until cutover, and `taxogall` has the same logging code.
   - A PR into `main` as a hotfix (recommended: production stops logging IPs now), with taxogall picking it up when main is merged in, plus a small PR into taxogall for its runbook.
   - `taxogall` only, fixed at cutover.
   - Two PRs, one into each.

## The change, for option (a)

1. `lib/gallformers_web/log_formatter.ex`: `GallformersWeb.LogFormatter`, a copy of oaks' module, its moduledoc saying it covers every `LoggerJSON.Plug` request line as well as Bandit's crash lines, and citing the privacy page.
2. `config/runtime.exs`: both formatters, lines 71 and 186, become `GallformersWeb.LogFormatter.new(metadata: :all)`, with the comment saying why.
3. `test/gallformers_web/log_formatter_test.exs`, after oaks':
   - a Bandit-shaped 5xx crash event (`conn` with `x-forwarded-for` and `user-agent`, `plug`, `request_id`, `domain: [:elixir, :bandit]`) formats with its message and `request_id` and no `request` key, IP or user agent;
   - a real `LoggerJSON.Plug` request line (call `LoggerJSON.Plug.telemetry_logging_handler/4` with a conn that has `remote_ip` and `x-forwarded-for` set, capture it through the formatter) keeps its method, path, status and `duration_us` and has no IP or user agent;
   - plain `Basic` would log the IP and user agent for both, so the tests prove it's the wrapper that keeps them out.
4. `lib/gallformers_web/endpoint.ex:48`: the comment says `remote_ip` is for analytics' daily hash and the rate limiter, and that logs never carry it.
5. Docs: on `main`, CODING_STANDARDS.md's "Application Logging" (the line shape without `request`, `jq` examples on `.message` and `.metadata.duration_us`, the formatter in `runtime.exs`, `GallformersWeb.LogFormatter`); on `taxogall`, the same in `runbooks/fly-operations.md`.
6. `mix precommit` passes before commit.

Option (b) adds a step 1 that, instead of only dropping the `conn`, puts the browser family, device type and bot flag (from the same parsing the analytics plug uses; search `lib/gallformers_web/plugs/analytics.ex` and `lib/gallformers/analytics.ex` before writing any) into the metadata, and tests that the full user agent never appears.

## After deploying (production, Jeff)

- The rotated `/data/logs/app.log*` files on the `gallformers_data` volume hold IPs and user agents from before the fix, up to 1 GB. Delete them once the fix is live, or let rotation age them out (that depends on traffic; at 50 MB a file it may take weeks).
- Check one request line and, if one occurs, one crash line in `fly logs` for a missing `request` block.

## Oak Compendium

Nothing to do. It keeps `OaksWeb.LogFormatter` and `Endpoint.log_level/1`.
