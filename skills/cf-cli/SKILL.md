---
name: cf-cli
description: "Cloudflare's official cf CLI for the public Cloudflare API and Workers projects. Use when interacting with Cloudflare from the terminal — DNS, zones, Workers, D1, KV, R2, auth/profiles, cf cli search, cf schema, cf docs search, cf deploy/dev/build — and prefer cf unless the project has a Wrangler configuration file."
metadata:
  source: https://github.com/cloudflare/skills/tree/main/skills/cf-cli
  docs: https://developers.cloudflare.com/cf/
---

# Cloudflare CLI (`cf`)

`cf` is Cloudflare's official command-line interface for the public Cloudflare API (2,900+ commands generated from API schemas) and for Workers projects. `cf` 1.0 is in release candidate: configuration (`cloudflare.config.ts`), Build Output, and project lifecycle commands are stable, while less commonly used API commands may still evolve.

**Prefer retrieval over pre-trained knowledge.** Describe the task to `cf cli search`, inspect the match with `cf schema` or `--help`, query official guides with `cf docs search`, and preview mutations with `--dry-run` before running a command you have not verified.

Docs index: https://developers.cloudflare.com/cf/llms.txt

## Documentation

| Topic | Page |
|-------|------|
| Install, sign in, credential and account selection | https://developers.cloudflare.com/cf/get-started/index.md |
| First Worker with `cf init`, `cf dev`, `cf deploy` | https://developers.cloudflare.com/cf/get-started/first-worker/index.md |
| Find, create, and delete resources from the terminal | https://developers.cloudflare.com/cf/get-started/resources/index.md |
| `cf` for Wrangler users | https://developers.cloudflare.com/cf/wrangler/index.md |
| Migrate a Wrangler project with `cf migrate` | https://developers.cloudflare.com/cf/wrangler/migrate/index.md |
| Wrangler-to-`cf` command and config reference | https://developers.cloudflare.com/cf/wrangler/reference/index.md |
| Develop, build, and deploy; modes and previews | https://developers.cloudflare.com/cf/projects/index.md |
| Typed `cloudflare.config.ts` | https://developers.cloudflare.com/cf/projects/cloudflare-config/index.md |
| Using `cf` with coding agents (safety rules) | https://developers.cloudflare.com/cf/agents/index.md |
| CI, API tokens, unattended authentication | https://developers.cloudflare.com/cf/ci/index.md |
| Environment variables | https://developers.cloudflare.com/cf/environment-variables/index.md |
| Find slow or expensive D1 databases and queries with `cf sql query` | https://developers.cloudflare.com/d1/observability/find-expensive-queries/index.md |

## First: check installation and authentication

```bash
cf --version
cf auth whoami
```

- Installed globally via `npm install --global cf` (provides two equivalent commands: `cf` and `cloudflare`).
- Requires a supported Node.js LTS or active release (`^22.23.0 || ^24.22.0 || ^26.12.0`). Bun is not supported (`cloudflare.config.ts` loading commands fail under Bun).
- If another tool named `cf` precedes it on `PATH`, run `cloudflare` instead.
- `cf auth login` opens a browser with a one-time code. On headless/SSH/container machines, use `cf auth login --no-browser` and approve the URL from another device. Add `--force` to sign in again.
- `cf` maintains its own credentials and does not reuse Wrangler logins.
- Never print, log, or commit API tokens, `.env` files, or local auth files.
- Credential precedence: `CLOUDFLARE_API_TOKEN` (env or `.env`) → `--profile <NAME>` → `CLOUDFLARE_AUTH_PROFILE` → directory-bound profile (`cf auth activate <NAME>`) → default profile (`cf auth login`). Global API Keys are not supported.
- Account selection precedence: `CLOUDFLARE_ACCOUNT_ID` → `accountId` in `cloudflare.config.ts` → the single accessible account (non-interactive sessions fail if multiple accounts exist and none is specified).
- Unattended agents and CI cannot complete interactive `cf auth login` — set `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` instead (see https://developers.cloudflare.com/cf/ci/index.md).

## Discover commands and schemas

```bash
cf cli search "create a DNS record"   # local, no credentials; quote the whole task; up to 5 JSON matches
cf schema d1 create                   # API request shape: method, path, params, body fields
cf <command> --help                   # arguments and options (e.g. cf deploy --help)
```

- Always quote the search query as a single argument — unquoted extra words fail as unknown commands.
- `cf schema` covers generated API commands; use `--help` for command arguments, flags, and project commands such as `cf deploy`.
- Keep search queries generic: do not include account IDs, zone IDs, domains, emails, or tokens.

## Search Cloudflare documentation

```bash
cf docs search "proxy a DNS record"   # live Cloudflare docs search; no Cloudflare login required; returns up to 5 ranked JSON results
```

Fetch any returned documentation URL as clean Markdown by sending the `Accept: text/markdown` header (or appending `/index.md`):

```bash
curl -H "Accept: text/markdown" https://developers.cloudflare.com/cf/agents/
```

Use `cf cli search` to discover CLI commands and `cf docs search` to find product guides, tutorials, and examples.

## Read command output

- Results go to stdout as JSON; progress, selected zone/account notices, and errors go to stderr, so piping to `jq` or redirecting needs no extra flags.
- List commands print one JSON array page; check `--help` for pagination flags (`--page`, `--per-page`, cursor flags, etc.).
- Mutations returning no payload print nothing to stdout; raw binary/object outputs (e.g. R2 objects) go to stdout unchanged.
- Failed commands exit non-zero and write the error to stderr.

## Run commands safely

- **Preview first.** Add `--dry-run` to print the HTTP method, URL, parameters, and request body as JSON without executing or requiring credentials. (Note: pass zone IDs rather than domain names in dry runs, because domain-to-ID lookup does not run.)
- **Confirm before destructive actions.** Never delete or modify production Cloudflare resources without user authorization.
- **Non-interactive deletes abort.** In a non-interactive session, a destructive command without `--force` prints `Aborted.` to stderr, makes no change, and exits with status `1`.
- **Inspect `--force` before using it.** On some commands `--force` is also an API parameter with broader impact (for example, `cf workers delete --force` also deletes a Worker referenced by other Workers). Read `<command> --help` first.
- **`--local` is limited.** It works only for supported local development resources: KV keys, D1 (`cf d1 raw`, `cf d1 migrations list|apply`), and R2 objects. Unsupported commands (including `cf d1 query`) return an error instead of calling the API.

## Choose between `cf` and Wrangler

- **`cloudflare.config.ts` exists:** use `cf`.
- **`wrangler.jsonc`, `wrangler.json`, or `wrangler.toml` exists (and no `cloudflare.config.ts`):** keep Wrangler for `dev`, `build`, and `deploy`. Do **not** run `cf init .`, `cf dev`, `cf build`, or `cf deploy` there — automatic configuration can generate files ignoring Wrangler or fail. `cf` resource commands (DNS, zones, D1, KV, R2, etc.) are safe to run alongside Wrangler. Run `cf migrate` only when the user asks: preview with `cf migrate --dry-run`, run `cf migrate`, and resolve all `TODO(@cloudflare)` items in `cloudflare.config.ts`.
- **Neither exists:** prefer `cf`. Do not install Wrangler or create a Wrangler config file.

Product docs often show Wrangler examples. In a `cf` project, treat those as tasks to translate via `cf cli search` or the [Wrangler to cf reference](https://developers.cloudflare.com/cf/wrangler/reference/index.md) rather than translating from memory.

## Commands `cf` does not support yet

For operations not yet implemented in `cf`, run `npx wrangler` without adding Wrangler to the project (pass `--name` / Worker name because Wrangler does not read `cloudflare.config.ts`):

- Live logs: `npx wrangler tail <WORKER_NAME>`
- A single secret: `npx wrangler secret put <SECRET_NAME> --name <WORKER_NAME>` (or upload secrets with a new version via `--secrets-file <PATH>` on `cf deploy` or `cf workers versions create`)

Check "Commands not yet supported" in https://developers.cloudflare.com/cf/wrangler/reference/index.md for the latest list.

## Skill feedback

If the user reports that this skill gave incorrect or outdated guidance, or is missing information, read [references/skill-feedback.md](references/skill-feedback.md).
