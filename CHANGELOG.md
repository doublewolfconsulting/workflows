# Changelog

All notable changes to the reusable workflows and shared scripts. Format follows
[Keep a Changelog](https://keepachangelog.com); versions follow [semver](https://semver.org)
(see README "Versioning").

## [Unreleased]

## [1.0.0] - 2026-12-03

Baseline: the state of `main` after #103. Earlier history is in `git log`.

### psi-monitor
- Unscored Lighthouse categories are reported as N/A, not 0 (#103).
- PSI 400 responses are retried; pages whose PSI call errored are retried in full; Google's error message is logged with `key=` masked (#102).
- Playwright deps step fails fast and retries `apt` (#101).
- Pages are audited concurrently (`concurrency`, default 3), every request has a timeout, and a time budget (`timeout_minutes`, default 20) means a slow run still reports. A page that errors or is skipped now counts as a failure instead of passing (#100).
- Multi-page audit, all four PSI categories, per-category thresholds and a job summary (#81, #82).

### Other workflows
- AI-powered workflows (PR review, PSI diagnosis, template sync) support AWS Bedrock mode (#86 to #88).
- `site-test`, `pr-checks`, `pr-labels`, `index-notify`, `sync-md-to-gdoc` and `template-sync` as documented in README.
