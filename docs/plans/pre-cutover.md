# Pre-cutover to taxogall

This plan finishes moving GitHub Actions' secrets out of the repository before `taxogall` replaces `main` on production, so that every secret belongs to an environment. One secret is left, the Discord webhook, and its last step waits for the cutover itself.

Secret values go from 1Password straight into the command in Jeff's own terminal and never pass through an agent. Jeff merges every PR.

## Where it starts

- The repository's only secret is `DISCORD_WEBHOOK_URL`. The `production` environment holds the rest, and `release` holds none yet.
- `taxogall`'s `discord-release.yml` runs in `release`. `main`'s doesn't, so a release from `main` reads the repository's webhook.

## Move the Discord webhook into `release`

1. **Before the cutover, set the webhook in `release`.** In Jeff's terminal:

   ```sh
   op read -n "op://Private/<item>/<field>" | gh secret set DISCORD_WEBHOOK_URL -R jeffdc/gallformers -e release
   ```

   Confirm it with `gh secret list -R jeffdc/gallformers -e release`. Then change the webhook's row in `runbooks/fly-operations.md` to `release`. Doing this before the cutover is safe:
   - `taxogall`'s job runs in `release`, and an environment's secret takes precedence over the repository's.
   - `main`'s job has no environment, so it keeps reading the repository's copy.

   If the webhook isn't in 1Password, create a new one in Discord, save it in 1Password, set it as above, and delete the old webhook in Discord.
2. **At the cutover, delete the repository's copy.** Once `main` has `taxogall`'s `discord-release.yml`, run `gh secret delete DISCORD_WEBHOOK_URL -R jeffdc/gallformers`. The first release after the cutover checks it: its post must reach Discord.

## Done when

- `gh secret list -R jeffdc/gallformers` shows no repository secrets.
- A release has posted to Discord with the webhook read from `release`.
