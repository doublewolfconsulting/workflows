# Workflows Repo — Claude Context

This repo (`doublewolfconsulting/workflows`) hosts reusable GitHub Actions workflows
and shared scripts. The primary consumer is `doublewolfconsulting/consulting.doublewolf-static`.

## Architecture

- `.github/workflows/site-test.yml` — reusable workflow (`workflow_call`) that:
  1. Checks out the caller's repo + this workflows repo into `_wf/`
  2. Installs dependencies for both
  3. Installs Playwright + system deps
  4. Builds the caller's site (`npm run build`)
  5. Serves `dist/` on port 3000 via `_wf/node_modules/.bin/serve`
  6. Runs `node scripts/site-test.mjs` from the **caller's** repo
     (`NODE_PATH=_wf/node_modules` makes Playwright available)

- `scripts/` — shared scripts (PSI monitor, Google Doc sync, etc.)

## Pending tasks

- **Cut the releases.** After this PR merges, someone with tag-push rights runs `scripts/backfill-tags.sh --push` (backdated `v0.1.0` to `v1.0.0` plus floating `v1`; this session's proxy refuses tag pushes), then move the callers off `@main`: Mash (`build.yml`, `deploy.yml`, `psi-monitor.yml`, `template-sync.yml`, the four `sync-*-to-gdoc.yml`) and the DW static template. Each is a one-line change per workflow in that repo's own PR.


## Recently completed

### Proprietary LICENSE (2026-12-07)
`LICENSE` added: all rights reserved, public only so client repos can call the workflows; names the Double Wolf Tools by product name (Double Wolf Site Template, Double Wolf Workflows, Double Wolf Dev Tools, current repo in brackets), the same list as the template's `LICENSE` and Mash's `NOTICE.md` (template ADR-022). `package.json` `license: UNLICENSED`. No behaviour change, so no release needed beyond the next one.

### Versioning introduced (2026-12-04)
Semantic versions, `CHANGELOG.md`, README "Versioning" section (pin `@v1`, not `@main`), release steps. Backdated series `0.1.0` to `1.0.0` from git history, `1.0.0` = `main` on 2026-12-03 (after #103), PSI monitor entries throughout. No tag exists yet (see Pending tasks).

### psi-monitor: unscored categories were reported as 0 (2026-12-02)

The first full Boreas run after #102 (35 pages, no PSI errors) showed Best Practices 0 / FAIL on `/our-etfs/aipowr/`, `/quantm/` and `/luxury/` (sometimes on one strategy only) while every other page scored 92. Cause: Lighthouse sets a category score to `null` when a weighted audit in it errors, and `extractMetrics` did `Math.round(cats[x].score * 100)`, which is `0` for `null`, so the threshold check saw a real 0. Changes: `categoryScore()` keeps a missing score as `null` (a genuine 0 stays 0); `logPageResult` prints `NOT SCORED: <category> <strategy> - errored audits: <id (message)>` using the category's `auditRefs`; the issue table already shows `N/A` for null. A null score is not a failure and is not retried. Verified with unit checks of `categoryScore` and `erroredAudits` only; not run against live PSI. **Open:** which audit errors on the AED pages is still unknown; the next live run will name it.

### psi-monitor: restore 400 retries, retry errored pages, log Google's error (2026-12-02)

First full Boreas run after the concurrency fix (35 pages, 7m22s) ended with 10 pages in PSI error. My change had cut a 400 to one retry after 5 s on the assumption that a 400 is permanent; the log showed 39 400s, 25 of those pages succeeding on a later attempt, so a 400 from PSI is often transient (Google cannot queue the analysis under load, which the original code comment already said). Changes: 429/400/5xx all retry up to 3 times (10/20/30 s + jitter); pages whose PSI call errored are included in the batch retry pass and re-run in full (before, only scored pages that fell below threshold were retried, so an errored page stayed an error); Google's error message is logged on every 400 with any `key=` masked; default `concurrency` 4 to 3; the all-pages Playwright audit no longer visits the homepage twice when `SITE_URL` and its `PAGES` entry differ only by a trailing slash (the Boreas run audited 36 targets for 35 pages). Verified with a mocked PSI endpoint: 2 failures per call recover in the first pass; 4 failures per call error in the first pass and recover in the retry pass with no issue raised. Not verified against live PSI.

### psi-monitor: survive a stalled apt mirror in the Playwright deps step (2026-12-02)

The first Boreas run after the concurrency fix failed before auditing anything: `npx playwright install-deps chromium` normally takes ~11 s but one Ubuntu mirror connection stalled for 94 s and the step's 2-minute `timeout-minutes` cancelled it. The runner image already has the Chromium libraries; the step only downloads fonts, so it hits the mirror on every run. Now the step writes an apt config first (`Acquire::http(s)::Timeout "20"`, `Acquire::Retries "3"`) so a stuck connection fails fast and retries, and the step cap is 5 minutes. Considered and not done: running the job in the `mcr.microsoft.com/playwright` container (tag must track the npm `playwright` version, which Dependabot bumps), larger runners (cost), and dropping `install-deps` (untested; only fonts are missing). Not yet verified on a real runner under a stall; the 2 Dec failure is the only reproduction.

### psi-monitor: stop timing out on large sitemaps (2026-12-02)

The Boreas monitor hit the hard-coded 20-minute job timeout once its sitemap passed ~20 pages. Cause: `scripts/psi-monitor.mjs` audited pages one at a time with a 10 s sleep between mobile and desktop and 5 s between pages (~75 s/page), the retry pass re-ran both strategies for every failing page after a 2-minute wait, a permanent PSI 400 was retried like a transient error (~90 s/page), and no network call had a timeout. Changes: pages audited `concurrency` at a time (new input, default 4) with mobile/desktop in parallel; sleeps removed; retry re-runs only the failing strategy after 45 s; 400 gets one quick retry; 120 s per-PSI-request timeout and 5 min on the Claude/Bedrock call; link checker concurrent; Lighthouse detail logged only for failing pages; new `timeout_minutes` input (default 20) with a time budget that stops starting PSI calls 8 minutes before it. **Behaviour change:** pages with a PSI error or skipped for budget now count as failures (they used to count as passing, hiding total PSI outages). Verified with a mocked PSI endpoint (24 calls in 3.4 s vs ~100 s sequential); not yet run against live PSI. New opt-in input `site_audit_all_pages` (default false) runs the Playwright console/network/link audit on every page in `pages`, findings prefixed with the page path, links de-duplicated (cap 40). Callers (boreas-website, mash, dw-static) need no change; they can drop their page caps once a live run confirms timings.

### pr-checks: one job instead of three (2026-11-18)

`pr-checks.yml` now runs a single job, `checks` (displayed as "PR checks"), with the PR body, branch name and doc consistency checks as steps. Reason: GitHub bills each job rounded up to a whole minute and the three checks take seconds each, so every push to a PR billed 3 minutes for about 20 seconds of work (a docs PR pushed 8 times in `boreas-website` cost an estimated 32 billed minutes together with the review job). Steps after the first use `!cancelled()` so all failures still show in one run. Inputs are unchanged, so callers need no change. Callers: `boreas-website` and this repo. The old job names ("PR body", "Branch name", "Doc consistency") no longer exist as status checks; no repo has them as required checks (branch protection is not available on the private repos). Standing rule added to `CLAUDE.md`: push once, draft PRs, rerun failed jobs only.

### sync-md-to-gdoc: pin Python 3.12 (2026-11-06)

`ubuntu-latest` moved to Ubuntu 26.04 and its default Python has no `lxml==5.4.0` wheel, so every
Markdown-to-Google-Doc sync failed at `pip install` (last green run before that: 31 May 2026).
Added `actions/setup-python@v6` with Python 3.12 before the dependency install. Found when the
new Mash AEO brief sync failed on its first run.

### All AI scripts: Bedrock production-ready (2026-10-02, PRs #86–88)

All three AI scripts (`pr-review.mjs`, `psi-monitor.mjs`, `template-sync.mjs`) and their
reusable workflows now support AWS Bedrock via OIDC. Three PRs were required to get it
fully working:

**PR #86** — Core Bedrock switch: `USE_BEDROCK=true` env var, temp-file invoke via
`aws bedrock-runtime invoke-model`, conditional `configure-aws-credentials@v4` step in
all three workflows, `ANTHROPIC_API_KEY` now `required: false`. `template-sync` strips
`anthropic-beta` header and `cache_control` in Bedrock mode (not supported on Bedrock).

**PR #87** — `file://` → `fileb://`: AWS CLI `file://` treats body as ASCII text and
errors on any non-ASCII characters in the diff content (em dashes, Unicode, etc.).
`fileb://` reads as binary. Fix applied to all three scripts.

**PR #88** — Inference profile model ID: Claude 4.x models require an inference profile;
direct invocation of `anthropic.claude-sonnet-4-6` returns `ValidationException`.
Corrected default to **`us.anthropic.claude-sonnet-4-6`** in all three scripts and
workflow `bedrock_model_id` input defaults.

IAM policy for the OIDC role also required two fixes (applied directly to Terraform):
- Two ARN formats needed: foundation model (`arn:aws:bedrock:*::foundation-model/...`)
  AND inference profile (`arn:aws:bedrock:*:ACCOUNT:inference-profile/us.anthropic...`)
- Wildcard region is mandatory — cross-region inference profiles route to whichever US
  region has capacity (us-east-1, us-east-2, us-west-2, etc.)

**Caller setup**: `id-token: write` permission + `aws_role_arn: ${{ vars.AWS_BEDROCK_ROLE_ARN_STAGING }}` in the `with:` block. All three caller repos (boreas, mash, dw-static) have the variable set to `arn:aws:iam::345804339234:role/staging-boreas-ci-pr-review`.


### psi-monitor: accessibility audit detail in extractLighthouseDetail (2026-08-09, PR #84)

`extractLighthouseDetail()` previously only captured performance-related Lighthouse audits (opportunities, diagnostics, LCP, CLS). When accessibility thresholds failed, Claude received only the failing score with no element-level context — making confident diagnosis and patch generation impossible.

Added a new accessibility section showing audits with score < 1:
- `color-contrast` — with `contrastRatio` and `thresholdRatio` per failing element
- `image-alt`, `label`, `heading-order`, `link-name`, `button-name`, `aria-hidden-body`, `duplicate-id-active`

Up to 5 failing elements shown per audit with HTML snippets. Zero output when all pass.

Motivation: Mash issue #268 (A96/95 on two posts) — auto-diagnosis had no element detail, so Claude gave low-confidence generic output. With this fix, the contrast ratio and failing element snippet would be included, enabling a precise patch.

### psi-monitor: fix missing &category= params (2026-08-09, PR #82)

PSI API without explicit `&category=` parameters only returns performance data by default — accessibility, best-practices, and SEO were silently dropped, showing as N/A in the monitor output. Added all four category params to the fetch URL: `&category=performance&category=accessibility&category=best-practices&category=seo`.

### workflows README reorder + PR Review known limitations (2026-08-09, PR #83)

Reordered README sections by generality (generic workflows first, DW-specific last). Added a "Known limitations" section to PR Review documenting: diff-only context, no code execution, `additional_context` as key lever, large PR degradation, heuristic retraction filter, not a replacement for human review on high-stakes changes.

### psi-monitor: multi-page, all categories, per-category thresholds, job summary (2026-08-09, PR #81)

- **Multi-page**: new `pages` input (JSON array); callers derive it from `cfg.pages` in a
  `generate-config` pre-job alongside `schema_config`. Adding a page to `cfg.pages` automatically
  adds it to the PSI audit. Backwards compatible — omitting `pages` defaults to `[site_url]`.
- **All 4 categories**: `extractMetrics()` now returns performance, accessibility, best-practices,
  and SEO from every PSI response. No extra API calls — all four are already in every response.
- **Per-category thresholds**: 8 new inputs (mobile + desktop per category). `0` = skip.
  Performance falls back to legacy `mobile_threshold` / `desktop_threshold` when not set.
- **Batch flakiness retry**: all failing pages collected first, single 2-min wait, then only
  failing pages retried. Previous single-page sequential retry would compound badly with N pages.
- **Job summary**: `writeSummary()` appends to `$GITHUB_STEP_SUMMARY` after every run
  unconditionally. Shows per-page scores table + full Lighthouse findings with ✅/⚠️/❌ icons
  (all audit items, not just score < 0.9) so optimisation opportunities are visible on passing
  runs. `extractAllFindings()` is separate from `extractLighthouseDetail()` which retains the
  score < 0.9 filter for Claude prompts.
- **Issue body**: per-page × per-category table format; columns only shown for checked categories.
- **Claude prompt**: LH detail sent only for failing pages — token cost proportional to failures.


### pr-review: per-line ✅/❌ indicators instead of blanket-per-decision (2026-07-24)

The visual indicators (PR #64) prefixed **every** line with ❌ whenever the overall
decision was `request_changes` — even lines the model itself described as resolved/not
blocking (which shouldn't be in the body per the prompt rules, but sometimes are anyway).
That made self-described non-issues visually indistinguishable from genuine failures.
Fixed by checking each line individually against `RETRACTION_SIGNALS` (the same list
already used to decide the overall approve/request_changes normalization) before choosing
its prefix — a retracted line now gets ✅ even inside an otherwise-failing review.

Also fixed a related bug found while testing this: `RETRACTION_SIGNALS` matching used
plain `.includes()`, so `'resolved'` matched inside "unresolved" and `'acceptable'`
matched inside "unacceptable" — a line describing a genuinely *unresolved* problem could
get silently filtered out as if it were retracted. Replaced with word-boundary regex
matching (`hasRetractionSignal()`), used both for the per-line prefix and the existing
aggregate decision-normalization check.

### pr-review: broad retraction signal detection (2026-07-22, PRs #65–69)

Five iterations to harden the retraction filter and prompt after observing new false-positive
patterns in production (boreas-website PRs #75 and #95):

**PR #65** — Prompt: "Withdrawn items must be omitted entirely. Never write an item you plan to
retract." Added after the model included items and then wrote "Withdrawing." in the same body.

**PR #66** — Script: retraction filter introduced. Body lines that match `FILE · ISSUE` format
AND contain a retraction signal are stripped before deciding. If nothing genuine remains after
filtering, normalize to `approve`. Initial signal list: "no issue", "no blocking", "withdraw",
"which is correct", "this is correct", "is correct", "resolved", "lgtm", "no action needed".

**PR #67** — Expanded retraction signals after observing "No blocking error." and "No issue."
variants not being caught. Added: "no error", "not blocking", "not a blocking", "not a factual",
"no factual".

**PR #68** — Expanded further after observing "Clarity issue only, not blocking." and "Must be
verified but not a blocker." Added: "clarity issue", "minor but", "minor and not",
"must be verified", "confirm the final".

**PR #69** — Switched to broad substring matching for all signals. Added: "internally
consistent", "acceptable", "is acceptable". Removed overly-specific exact-match variants in
favour of substrings that catch all observed phrasings without needing per-phrase entries.

All five PRs merged to main; boreas-website pulls the latest via `@main`.

### pr-review: add ✅/❌ visual indicators to review body (2026-07-22, PR #64)

Post-processes `result.body` in `pr-review.mjs` after Claude responds. Each line in an
approved review is prefixed with ✅; each issue line in a change-requested review is
prefixed with ❌. Makes the outcome immediately scannable in the GitHub PR timeline.

### pr-review: raise max_tokens + fix JSON escaping + add diff-scope instruction (2026-07-22, PRs #62 & #63)

**PR #62:** `max_tokens` raised from 2048 → 4096. Added JSON formatting rules to prompt:
use `\n` not raw newlines, never escape single quotes (`'` not `\'`). Fixes JSON parse
failures caused by truncated bodies or invalid escape sequences in long review responses.

**PR #63:** Added explicit diff-scope instruction to prompt: "Only flag content in '+' or
context lines. NEVER flag content from '-' lines as a current problem. Do not say 'may not
have been removed' or 'confirm if still present' — if you cannot confirm something is in a
'+' or context line, do not flag it." Prevents the reviewer from flagging removed content
as a current concern — a common false positive pattern on PRs with many intermediate commits.

### pr-review: remove owner_handle tagging (2026-07-22, PR #61)

Removed the `owner_handle` input from `auto-review.yml` and `OWNER_HANDLE` env var from
`pr-review.mjs`. The prompt instruction that tagged an owner handle in review bodies for
business/scope decisions is also gone. Callers no longer pass `owner_handle` — team reaches
the project owner directly if clarification is needed.

### pr-checks: block merge on unchecked checkboxes (2026-07-22, PR #60)

Added unchecked-checkbox detection to the `pr-body` job. Any `- [ ]` in the PR body
now fails with: "PR body contains unchecked checkboxes — complete the test plan before
merging". Checked boxes (`- [x]`) and bodies with no checkboxes at all pass fine.
Regex: `/^- \[ \]/m` (anchored to line start).

### pr-labels reusable workflow + drop AI-attribution failure (2026-07-20)

Added `.github/workflows/pr-labels.yml`: auto-labels PRs against `main` as `ai-authored`
(head branch matches `claude/` prefix — single signal, platform-assigned not self-reported) or
`ai-assisted` (PR body or any commit message matches a bank of patterns: commit trailers, tool
footers, session links, generic phrasing — deliberately multiple signal types rather than one
exact trailer format, so it can't be missed by using a slightly different convention). Labels
are created in the repo on first use if missing, and kept mutually exclusive.

This depends on the companion change in `pr-checks.yml`: removed the "No AI attribution" rule
from the `pr-body` job entirely (previously failed a PR if its body contained phrases like
"claude code" or "co-authored-by: claude"). The team is fine with that text appearing — this
also flips it from an adversarial thing PR authors had to strip out (see boreas-website#85,
where an auto-generated "Generated by Claude Code" footer failed the check and had to be
edited out) into a positive signal `pr-labels.yml` now reads directly from the PR body.

### pr-checks: allow claude/ branch prefix (2026-07-20)

`branch_pattern` default was `^(feature|feat|fix|docs|chore|refactor|test)/`, which rejected
every AI-authored PR — Claude Code sessions are assigned `claude/<description>` branch names
by the platform, not chosen per-repo, and this applies regardless of whether the session's
work is docs or code. Added `claude` to the default pattern (and updated README). A prior fix
attempt overrode `branch_pattern` locally in `boreas-website`'s own `pr-checks.yml` caller
instead of here — that override should be removed now that the shared default covers it.

### PR Review reusable workflow (2026-07-18, fixes 2026-07-20)

Added `.github/workflows/auto-review.yml` + `scripts/pr-review.mjs`. Reusable `workflow_call` workflow that reviews every non-draft PR via a single Anthropic API call — no agentic loop.

**How it works:** checks out caller repo + this workflows repo into `_wf/`, runs `node _wf/scripts/pr-review.mjs`. The script calls `gh pr diff`, makes one API call to Claude Sonnet 4.6 with diff + `additional_context`, parses the JSON response, and posts `gh pr review --approve` or `--request-changes`.

Cost: ~$0.02–0.05 per review. Caller must include explicit `permissions:` block and enable "Allow GitHub Actions to create and approve pull requests" in the repo's Actions settings.

**Fixes applied (PRs #53–56, 2026-07-20):**
- `--body-file` instead of `--body` — review bodies containing regex special chars (`(`, `)`, `\`) broke shell quoting when passed inline
- Status check now exits 1 on `request_changes` — previously always exited 0, making the check green even when changes were requested
- `max_tokens` raised from 1024 to 2048 — long review bodies were being truncated, causing JSON parse failure
- Prompt clarifications: (1) diff shows only new changes — pre-existing file content is still present; (2) `prohibited_patterns` use `grep -iE` scoped to `docs/` only — unqualified patterns for invented fields are intentional

### PR Checks reusable workflow (feat/pr-checks-v2, 2026-07-18)

Added `.github/workflows/pr-checks.yml` — a reusable `workflow_call` workflow with three parallel jobs (merged into one job on 2026-11-18, see above):

1. **PR body** (`pr-body`): validates required sections (configurable, default `## Summary,## Test plan`), minimum body length (50 chars), and absence of AI/Claude attribution phrases
2. **Branch name** (`branch-name`): validates branch matches a configurable ERE pattern (default `^(feature|feat|fix|docs|chore|refactor|test|claude)/`); long-lived branches (`main`, `development`, `staging`) are always skipped
3. **Doc consistency** (`doc-consistency`): skipped when both pattern inputs are empty; otherwise diffs the PR against `base_ref`, filters changed files by `doc_path_filter` prefix, and runs:
   - **`prohibited_patterns`**: `PATTERN|||MESSAGE` pairs — fails if pattern IS found (e.g. wrong fund count, wrong S3 bucket name)
   - **`required_patterns`**: `PATTERN|||MESSAGE` pairs — fails if pattern is NOT found (e.g. canonical field name, required section header)
   Both use case-insensitive `grep -E`; comment lines (`#`) are skipped; failures shown as GitHub error annotations.

No secrets or external services required.

### index-notify: URL_DELETED support (28 June 2026)

- Added optional `deleted_urls` input to both `workflow_call` and `workflow_dispatch` triggers (default `''`)
- Made `urls` input optional (was `required: true`) to handle the case where only deletions occur
- Added `if: inputs.urls != ''` guard on existing "Submit to Google Indexing API" and "Submit to IndexNow" steps
- Added "Submit deletions to Google Indexing API" step: `if: inputs.deleted_urls != ''`, loops over `deleted_urls`, POSTs `"type": "URL_DELETED"`, `continue-on-error: true`
- IndexNow has no deletion concept — deleted URLs only go to Google Indexing API
- Updated README.md inputs table to document `deleted_urls`


### Template sync workflow upgrades (feat/template-sync-workflow, 2026-06-27)

Three upgrades to `scripts/template-sync.mjs` and `.github/workflows/template-sync.yml`:

1. **PRs instead of issues for findings**: auto-applied changes still get individual PRs.
   The summary (skipped items, manual review items, port-back recommendations) is now a
   single findings PR with no code changes rather than a GitHub issue. Falls back to an
   issue only if PR creation fails.

2. **Retainer estimates in every PR body**: the agent estimates hours for each auto-generated
   PR (`**Retainer:** X.Xh`) based on change complexity (minor guard = 0.25h, moderate
   improvement = 0.5h, significant multi-file change = 1-2h).

3. **Bi-directional sync via PRs**: when the agent identifies client improvements to port
   back to the template, it now creates PRs in the template repo directly using four new
   tools (`write_template_file`, `git_create_template_branch`,
   `git_commit_and_push_template`, `create_template_pr`). Requires `TEMPLATE_WRITE_TOKEN`
   secret (optional PAT with write access to the template repo). Falls back to issues if
   the token is absent.

Caller workflow added to `doublewolfconsulting/mash` at `.github/workflows/template-sync.yml`
(runs 1st of every month at 09:00 SGT, `working_directory: Deliverables/Website`).

## Completed tasks

### Task 3 — Add working_directory input to site-test reusable workflow (done 2026-06-20, PR #24)

**Problem:** Callers with website source not at repo root (e.g. Mash at `Deliverables/Website/`)
could not use the workflow — passing `working_directory` input caused a validation error:
`working_directory is not defined in the referenced workflow`.

**Fix:** Added `inputs.working_directory` (type: string, default: `.`) to the `workflow_call`
trigger. All caller-repo steps now use `working-directory: ${{ inputs.working_directory }}`.
The `serve` binary path and `NODE_PATH` use `${{ github.workspace }}` absolute paths so they
resolve correctly regardless of working directory.

### Task 2 — Add layout structure tests to the static site (done 2026-06-15)

**File:** `scripts/site-test.mjs` in `doublewolfconsulting/consulting.doublewolf-static`
(lives in the caller's repo, not here)

Added `testLayout(page, key)` and `testNowJsonLd(page)` helpers. Called from
`testHomepage`, `testFaq`, `testAbout`, and `testOtherPages`. Tests:

1. `<body data-page="X">` matches `page.layout.dataPage` (all pages)
2. `<main>` and `<h1>` carry canonical class strings from `cfg.layout.innerPage` (inner pages only)
3. Breadcrumb nav present/absent and correct depth per `page.layout.hasBreadcrumb` / `breadcrumbDepth`
4. h2 section headings present for pages with `page.layout.h2s` defined (currently `/now`)
5. `/now`: JSON-LD BreadcrumbList has exactly 3 items ending in `/`, `/about`, `/now`

### Task 1 — Fix Playwright browser install timeout (done 2026-06-13, revised 2026-06-13)

**Problem (revised):** The hang is in the post-download extraction/verification phase of
`npx playwright install chromium` itself — not in `--with-deps` / apt-get. The 170 MB
download completes in ~1s, then extraction hangs for exactly 15 minutes until job timeout.
**Fix:** Add browser caching keyed on `_wf/package-lock.json` (Playwright version) so
extraction only happens once. Skip the install step on cache hit. Add `timeout-minutes: 2`
on both browser and deps steps as a safety net.
```yaml
- name: Cache Playwright browsers
  uses: actions/cache@v4
  id: playwright-cache
  with:
    path: ~/.cache/ms-playwright
    key: playwright-${{ hashFiles('_wf/package-lock.json') }}

- name: Install Playwright browser
  if: steps.playwright-cache.outputs.cache-hit != 'true'
  run: npx playwright install chromium
  working-directory: _wf
  timeout-minutes: 2

- name: Install Playwright system dependencies
  run: npx playwright install-deps chromium
  working-directory: _wf
  timeout-minutes: 2
  env:
    DEBIAN_FRONTEND: noninteractive
```
