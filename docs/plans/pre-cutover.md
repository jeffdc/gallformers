# Pre-cutover to taxogall

This plan finishes moving GitHub Actions' credentials out of the repository before `taxogall` replaces `main` on production. When it's done, every secret belongs to an environment, the database backup reaches AWS through OIDC with no stored key, and the old backup user is gone. One step waits for the cutover itself.

Every `aws`, `tofu apply`, `fly` and secret-value step is Jeff's: he runs it himself, or an agent runs it once he approves that step. Secret values go from 1Password straight into the command in Jeff's own terminal and never pass through an agent. Jeff merges every PR.

## Where it starts

- On both `main` and `taxogall`, `db-snapshot.yml` gets its AWS credentials by assuming the `gallformers-backup` role with its GitHub OIDC token (`infra/README.md`, IAM).
- The old `litestream-gallformers` user has no access key, and `infra/iam.tf` no longer has the user, its policy attachment or the policy `LitestreamGallformersBackup`. They stay in AWS until the apply below.
- The repository still holds `LITESTREAM_ACCESS_KEY_ID`, `LITESTREAM_SECRET_ACCESS_KEY` and `DISCORD_WEBHOOK_URL`. The `release` environment holds no secrets yet.
- `taxogall`'s `discord-release.yml` runs in `release`. `main`'s doesn't, so a release from `main` reads the repository's webhook.

## Rules

- **Never run `tofu apply` from `main`.** `main`'s `infra/iam.tf` has no OIDC provider and no `gallformers-backup` role, so applying it would delete both and break the backup. Apply from an up-to-date `taxogall` only.
- **Check every plan before applying it.** Save the plan with `tofu plan -out=<file>`, and apply exactly that file.

## Retire the old backup user

1. **Apply the removal.** From an up-to-date `taxogall`, run `tofu plan -out=<file>` in `infra/`. It must show 3 to destroy (`aws_iam_user.litestream_gallformers`, `aws_iam_policy.litestream_gallformers_backup` and `aws_iam_user_policy_attachment.litestream_gallformers_backup`) and nothing else; then apply that file.
2. **Delete the repository secrets:** `gh secret delete LITESTREAM_ACCESS_KEY_ID -R jeffdc/gallformers` and `gh secret delete LITESTREAM_SECRET_ACCESS_KEY -R jeffdc/gallformers`.
3. **Archive the Litestream items in 1Password.**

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
- No Fly app holds a Litestream key.
- The `litestream-gallformers` user is gone from AWS and from `infra/iam.tf`.
- A release has posted to Discord with the webhook read from `release`.
