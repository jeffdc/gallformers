# Replace Auth0

Curators and admins log in with Gallformers' own login instead of Auth0: a password and a second factor, no sign-up, accounts made by setup link, and roles kept in the database. The login comes from heartwood's `heartwood_accounts` package, which heartwood's plan (`docs/plans/accounts.md` there) builds out of Oak Compendium's login, and Oak Compendium moves onto it first. This plan is Gallformers' adoption, built on `taxogall`.

## Today

- Auth0's hosted login, through Ueberauth (`/auth/auth0`, `AuthController`). The app holds no passwords.
- Roles (`admin`, `superadmin`, `operator`) are set in Auth0 and arrive as the `https://gallformers.org/roles` claim. They're copied into the session at login and stay there until the next one, so a role removed in Auth0 keeps working until then.
- A user exists three ways: the Ueberauth response, the `Auth0User` struct in the session, and the `users` row (keyed by `auth0_id`, made at first login, holding the profile). The web layer passes the session struct around and looks the row up by `auth0_id` where it needs one (`RequireAdmin`, `UserAuth`, the profile pages).
- `users.id` is what audited writes (`Audit.Actor`) and the `*_user_id` foreign keys point at.
- In dev, `dev_auth_bypass` signs in "Dev Admin" with every role.

## Scope

- **Login:** email and password, then a TOTP code or a recovery code; setup links; sudo mode for changing the password and the recovery codes; rate limits. All of it from `heartwood_accounts`; the pages and controllers are Gallformers', in its design system.
- **The `users` row is the user.** It gains the login fields and the roles, and the session holds a session token that resolves to the row on every request. `Auth0User`, the session copy, `/admin/refresh-session` and `get_user_by_auth0_id` go, and `current_user` is the row everywhere.
- **Roles in the database,** read on every request, with the same three roles and the same meanings. A change takes effect at once and ends that user's sessions.
- **Who did what stays:** existing users keep their rows and ids, so the audit history, the About page and every `*_user_id` are untouched.
- **Dev:** a dev-only login (only with `dev_routes`) in place of `dev_auth_bypass`, so agents on a VM reach the admin pages with no third-party account. The E2E tests use it.
- **Auth0 out:** `ueberauth` and `ueberauth_auth0`; the `/auth/*` routes; the `AUTH0_*` config and Fly secrets; `cdn.auth0.com`, and `s.gravatar.com`, which nothing in the app uses, from the CSP; the Auth0 lines in the privacy page, `docs/domain/admin-onboarding.md` and `docs/architecture/`. Once it's live, the maintainer deletes the Auth0 application and tenant.

Not in scope: sign-up, and passkeys (they would come through heartwood, for both apps).

## Decisions

- **No sign-up.** Only curators and admins log in. The maintainer makes each account with a setup link from `Gallformers.Release`, over `fly ssh`, as Oak Compendium does.
- **A second factor for everyone,** as in Oak Compendium.
- **Existing people are linked to their rows, not recreated.** The setup-link command takes the person's email and roles and, for someone who has logged in before, the `auth0_id` of their row; completing the link puts the credentials on that row. The emails and roles come from one export of Auth0's users, which the maintainer makes and which is never committed (it holds personal data). People with no role any more keep their profile and history, and get no credentials.
- **Setup links last longer than Oak Compendium's 15 minutes,** since they reach curators by message, across time zones, and they still work once only. Leaning: 72 hours.
- **`auth0_id` stays until everyone has moved,** for the linking, then it's dropped.
- **`LOGIN_ENCRYPTION_KEY`** (32 bytes, base64) is a new production Fly secret. It never goes on a VM or into a dev environment, and doesn't need to: a copy of production's data holds only password hashes and encrypted TOTP secrets, useless without it.
- **It goes live with `taxogall`,** since production runs `main`; Auth0 stays on `main` until then, and the setup links go out when it ships.

## Open

- **Who sets roles after setup:** superadmins on the Users page (today it only switches "show on the About page"), or only the maintainer, through the release command. Leaning: the Users page.
- **Without `LOGIN_ENCRYPTION_KEY`, production** refuses to boot, or does what Oak Compendium does: warns, serves the public pages and fails every login. The backlog's "missing production secrets fail silently" argues for refusing.
- **Agent API tokens** now, or when an agent first needs the API. The package carries them either way.
- **The dev login's roles:** every role, as the bypass gives today, or a choice of role, so a page can be checked as a plain admin.
