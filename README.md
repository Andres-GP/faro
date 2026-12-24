# faro

Self-hosted LLM observability for my portfolio apps, running on Oracle Cloud's
Always Free tier for **$0 a month**.

[Langfuse](https://langfuse.com) v4 (open source, MIT) on one Ampere A1 machine,
provisioned with OpenTofu, served over HTTPS by Caddy, and deployed by merging to
`main`. Three apps send it traces over OpenTelemetry:

| App | What gets traced | Content captured |
| --- | --- | --- |
| [gapless](https://github.com/Andres-GP/gapless) | extraction and assistant calls, tokens, latency, guardrail result | **none**: pension records never leave the app, only counts and timings |
| [duediligente](https://github.com/Andres-GP/duediligente) | analyst agent: tool steps, model calls, guardrails | question and answer (public company data) |
| [trifecta](https://github.com/Andres-GP/trifecta) | analyst agent and the CI agent eval, with scores | question and answer (public company data) |

## Architecture

```mermaid
flowchart LR
  subgraph Vercel
    A[gapless] & B[duediligente] & C[trifecta]
  end
  GH[GitHub Actions<br/>agent eval] -->|traces + scores| CAD
  A & B & C -->|OTLP/HTTP after the response<br/>fail-open, 3 s timeout| CAD
  subgraph OCI["OCI Always Free · Ampere A1 · 2 OCPU / 12 GB"]
    CAD[Caddy<br/>Let's Encrypt] --> WEB[langfuse-web]
    WEB --> PG[(Postgres)] & CH[(ClickHouse)] & RD[(Redis)] & S3[(MinIO)]
    WK[langfuse-worker] --> PG & CH & RD & S3
    T[systemd timer<br/>git pull every 5 min] -.->|docker compose up| WEB
  end
```

**Fail-open.** Apps export traces with Next.js `after()`, so the user's response is
already sent when the export starts. A 3 second timeout and a swallowed error mean
that if this box is down, the apps don't notice.

**Pull-based deploys.** The server holds no CI credentials and accepts no inbound
deploy traffic. A systemd timer fetches `main` every 5 minutes and runs
[`deploy/update.sh`](deploy/update.sh), which re-runs `docker compose up --wait`.
Merging a PR is the deploy; Dependabot PRs bump pinned image tags.

**Fitting in 12 GB.** Langfuse recommends 4 cores and 16 GB. At portfolio traffic,
2 cores and 12 GB are enough once every service has a memory cap (about 10 GB in
total) and ClickHouse runs with smaller caches, a 4-thread merge pool and no system
log tables ([`deploy/clickhouse`](deploy/clickhouse)). A 4 GB swap file absorbs merge
spikes.

## Staying at $0

- The account is never upgraded to Pay As You Go, so Oracle has no way to bill it.
- A quota policy ([`infra/guardrails.tf`](infra/guardrails.tf)) zeroes every compute
  shape in the tenancy and gives back only the Always Free ones (A1: 2 OCPU / 12 GB,
  E2.1.Micro) plus 200 GB of block storage. Paid shapes report an effective quota
  of 0, so they cannot be created, even by a click in the console.
- A $1 monthly budget alerts by email on the first cent of actual spend, and on any
  forecast spend. It should never fire.
- OpenTofu variables are validated against the Always Free limits (2 OCPU, 12 GB,
  200 GB of block storage), so a typo cannot ask for a paid shape.
- Oracle reclaims Always Free machines that stay under 20% CPU, network *and*
  memory for a week. Langfuse with ClickHouse keeps memory well above that.
- HTTPS uses an [sslip.io](https://sslip.io) hostname, so there is no domain to buy.

## Deploy your own

Requirements: an OCI account (Always Free), the OCI CLI with an API key profile,
OpenTofu ≥ 1.6, and a fork of this repo (the server clones `repo_url`).

```bash
cd infra
cat > terraform.tfvars <<EOF
tenancy_ocid = "ocid1.tenancy.oc1..."
oci_profile  = "DEFAULT"
ssh_cidr     = "$(curl -s https://checkip.amazonaws.com)/32"
repo_url     = "https://github.com/<you>/faro.git"
EOF
tofu init && tofu apply

tofu output url                 # https://faro-<ip>.sslip.io, ready in ~10 minutes
tofu output -raw admin_password # login: tofu output admin_email
```

Every secret (database passwords, Langfuse keys, the admin password) is generated
by OpenTofu, written once to `/opt/faro/.env` on first boot, and lives in local
state only. State and `terraform.tfvars` are git-ignored.

If the region has no Ampere capacity (`Out of host capacity`, common on the free
tier and reported to last from hours to weeks), let a script retry for you:

```bash
INTERVAL=180 scripts/wait-for-capacity.sh   # optional ON_SUCCESS=./hook.sh
```

It stops on success or on any error that is not about capacity. Or point the apps at [Langfuse Cloud](https://langfuse.com/pricing)'s free Hobby plan:
the integration is the same, only the URL and keys change.

## CI

- **Static**: `tofu fmt` and `tofu validate`, ShellCheck, `docker compose config`.
- **Smoke**: boots the production compose file on the runner, sends a trace over
  OTLP and a score through the public API, and reads both back
  ([`scripts/smoke.sh`](scripts/smoke.sh)).
- **Health**: pings the live instance every 6 hours. A failed run emails me.

## Operations

```bash
ssh -i ~/.ssh/faro_ed25519 ubuntu@<ip>
sudo journalctl -u faro-update -n 50        # last deploys
sudo docker compose -p faro ps               # service status
sudo docker stats --no-stream                # memory against the caps
```

## License

MIT
