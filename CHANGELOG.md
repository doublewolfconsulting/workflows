# Changelog

All notable changes to the reusable workflows and shared scripts. Format follows
[Keep a Changelog](https://keepachangelog.com); versions follow [semver](https://semver.org)
(see README "Versioning").

Versions up to 1.0.0 were **backdated** from git history on 2026-12-04: each is tagged on
the commit that finished it, with the tag dated to that commit (`scripts/backfill-tags.sh`).
Dependabot bumps are not listed. History before 2026-07-20 is not in this repository.

## [Unreleased]

### Repository
- Proprietary `LICENSE` (all rights reserved; public only so client repositories can call the workflows) naming the Double Wolf Tools; `package.json` `license` set to `UNLICENSED`. No workflow or script change.

## [1.0.0] - 2026-12-03 (`9741d50`)

First stable cut: the PSI monitor is resilient to Google API load and reports honestly.

### psi-monitor
- Unscored Lighthouse categories are reported as N/A, not 0 (#103).

## [0.7.1] - 2026-12-03 (`c002cd8`)

### psi-monitor
- PSI 400 responses are retried; pages whose PSI call errored are retried in full; Google's error message is logged with `key=` masked (#102).
- Playwright deps step fails fast and retries `apt` (#101).

## [0.7.0] - 2026-12-03 (`9521867`)

### psi-monitor
- New optional input `site_audit_all_pages` (default `false`): runs the Playwright console, network and link audit on every page instead of only the homepage; findings are prefixed with the page path and links are capped at 40 (#100).
- Pages are audited concurrently (`concurrency`, default 3), every PSI request has a timeout, and a time budget (`timeout_minutes`, default 20) means a slow run still reports. A page that errors or is skipped counts as a failure instead of passing (#100).

## [0.6.1] - 2026-11-18 (`e6e9d8e`)

- pr-checks run as one job to save billed Actions minutes (#97).
- pr-review takes the last decision object when the reply has prose before the JSON (#94).
- sync-md-to-gdoc pins Python 3.12 (#92).

## [0.6.0] - 2026-10-02 (`ec2f8de`)

- AI-powered workflows (PR review, PSI diagnosis, template sync) support AWS Bedrock mode, with `fileb://` request bodies and the inference profile ID that Claude 4.x needs (#86 to #88).

## [0.5.1] - 2026-08-09 (`ad807c4`)

### psi-monitor
- All four PSI categories are requested explicitly (#82); accessibility audit details are included in the findings (#84).

## [0.5.0] - 2026-08-09 (`c214d4d`)

### psi-monitor
- **Multi-page audit** (`pages`), all four categories (performance, accessibility, best practices, SEO), per-category mobile and desktop thresholds, and a job summary on every run (#81).

## [0.4.0] - 2026-08-08 (`3c30cc5`)

### psi-monitor
- Cloudflare-proof site audit: `waitUntil: load` instead of `networkidle` (#73, `4b2dee0`), bot-detection bypass (#74), schema validation by plain `fetch()` and run before the site audit (#75, #76), fresh browser per schema URL and per link, GET instead of HEAD in the link checker (#77 to #79). Documented in #80.

## [0.3.0] - 2026-07-24 (`40cefb2`)

### pr-review
- Per-line pass/fail indicators, withdrawn or non-blocking items no longer trigger "request changes", broader retraction detection, owner tagging removed (#61 to #70).

## [0.2.0] - 2026-07-21 (`7e57868`)

### pr-labels, pr-checks
- New `pr-labels` workflow (#59); pr-checks fails when a test plan has unchecked boxes (#60) and allows the `claude/` branch prefix (#58).

## [0.1.0] - 2026-07-20 (`7bde8e1`)

Earliest commit in this repository's history.

- `pr-review`, `pr-checks`, `site-test`, `index-notify`, `sync-md-to-gdoc`, `template-sync` and a single-page `psi-monitor` (inputs `site_url`, `mobile_threshold`, `desktop_threshold`, `context_files`, `schema_config`).
