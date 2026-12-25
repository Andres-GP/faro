# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [0.2.1] - 2026-12-25

### Changed

- Caddy 2.11.9, Redis 8.10, ClickHouse 26.3.82.2 and OCI provider 10.

## [0.2.0] - 2026-12-24

### Added

- Quota policy that only allows Always Free compute and storage: paid shapes have an effective quota of 0.
- $1 monthly budget with email alerts on any actual or forecast spend.
- `scripts/wait-for-capacity.sh` retries the launch on "Out of host capacity" and stops on any other error.

## [0.1.1] - 2026-12-24

### Fixed

- Smoke test checks the trace shape the v2 observations API returns (agent span plus a generation).
- Scores are sent as an array, as the public API expects.
- Dependabot stays on the Postgres major and ClickHouse minor that Langfuse tests upstream.

## [0.1.0] - 2026-12-24

### Added

- OpenTofu stack for one Always Free Ampere A1 machine on OCI, with limits validated.
- Langfuse v4 compose file capped to fit 12 GB, behind Caddy with Let's Encrypt.
- Pull-based deploys: a systemd timer applies `main` every 5 minutes.
- CI with static checks and an end-to-end smoke test; a scheduled health check.
