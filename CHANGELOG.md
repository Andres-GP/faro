# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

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
