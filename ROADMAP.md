# Prompt Pilot release roadmap

Target: **1.0.0 release candidate** for a dependable Windows desktop prompt workflow.
Stable release status stays open until the acceptance evidence below exists.

## Completed foundation

- [x] Automatic local session logs with credential redaction.
- [x] Diagnose the Anthropic 404 with live metadata evidence and correct the Bedrock prefix.
- [x] Native Windows startup/XAML/mock-provider/cancellation regression baseline.

## 1. Provider reliability and spend controls

- [x] One shared request engine for Refine, Answer, model discovery and connection tests.
- [x] Correct GitHub Models identity/endpoints; migrate legacy provider settings.
- [x] Discover models and test a real short generation from provider settings.
- [x] Model-specific, sourced pricing; unknown prices stay unknown.
- [x] Bound iterations/output and enforce a conservative per-run request budget.
- [x] Consistent HTTP errors, transient retries, timeout handling and cancellation.

## 2. Complete desktop workflow

- [x] Refine and Answer run without blocking the UI; preserve completed revisions on cancel/failure.
- [x] Save/recover full sessions and export readable Markdown without credentials.
- [x] Original/revision comparison, selectable history, clear progress and next actions.
- [x] Explicit text-file inclusion with preview, size/encoding limits and accurate status.
- [x] Profiles/examples that preserve user intent without assuming a particular stack.
- [x] Bounded log retention and actionable startup/configuration errors.

## 3. Product validation

- [x] Representative prompt corpus with constraint-preservation checks and recorded live outputs.
- [x] Full Windows automated suite using real core/startup/UI workflow paths.
- [x] Live Anthropic/OpenAI Refine/Answer acceptance; native cancellation/error checks. GitHub live acceptance remains open below.
- [x] Session restart recovery and packaged-EXE smoke under a fresh data directory.
- [x] Explicitly record unavailable providers or account-policy failures; no blanket live-support claim.

## 4. Release engineering

- [x] One-click launcher with single-instance/restart behavior.
- [x] Reproducible portable build with pinned build dependency, manifest and checksums.
- [x] Windows CI workflow for tests/build/packaged smoke runs on GitHub-hosted Windows runners (five successful runs through d4a43ae, 2026-12-09).
- [x] Consistent version, changelog, MIT license, privacy/support and release instructions.

## 5. Model discovery and independent defaults (active)

- [x] Coding plan and documented schemas/decision policy.
- [x] Independent refinement/answer defaults, migration and explicit pins; preserve restored sessions.
- [x] Cached provider discovery, weekly open-app checks and actionable compatibility/pricing status.
- [x] Optional discovery-only CLI/scheduled-task tooling for closed-app checks.
- [x] Expanded synthetic cases, repeated baseline/candidate comparisons and fixed downstream evaluation.
- [x] Explicit paid-evaluation opt-in, per-run/monthly ceilings and persistent reservations before dispatch.
- [x] Explainable recommendations with coverage, cost/latency, freshness and provenance gates.
- [x] Explicit acceptance and rollback affecting future sessions, with an audit trail.
- [x] Native model-management UI with progress, cancellation and evidence inspection.
- [x] Automated/native/live validation, release documentation and rebuilt portable candidate.


## 6. Current-product presentation and saved-key correction

- [x] Replace the old Pages concept with a responsive, accessible offline workflow illustration and current product overview.
- [x] Curated synthetic scenarios, revision comparison, answer-source choice and dated recorded model decisions; actual desktop capture and release limits.
- [x] Integrate a self-contained portfolio demo, project/intake/artifact records and explicit Release candidate status.
- [x] Validate browser workflows/mobile layout, portfolio content/lint/types/static build.
- [x] Remove security-module autoload dependency from saved-key protection; preserve existing DPAPI format.
- [x] 66 native tests and rebuilt packaged startup; both real EXE discovery buttons passed with an existing encrypted Anthropic key, metadata only.
- [x] Publish and verify the updated Pages demo (0e9b3f1; live files match local hashes; public Chromium desktop/mobile workflow passed).

## External release acceptance

An independent review received 2026-12-08 reached the same conclusion and is kept as
[docs/Distribution-readiness-assessment.md](docs/Distribution-readiness-assessment.md).

- [ ] Resolve GitHub Models live catalog response and verify generation with account-appropriate pricing.
- [x] Run the new Windows CI workflow on GitHub after the reviewed changes are pushed. *(completed: 2026-12-09; five successful `windows-latest` runs, latest on d4a43ae)*
- [ ] Clean Windows machine installation/launch and upgrade acceptance on at least two uncontaminated Windows 10/11 machines: non-admin user, redirected or OneDrive AppData, a path containing spaces, 125/150/200% display scaling, and upgrade from rc.1 and rc.2 with settings and sessions preserved.
- [ ] Small beta cohort completes the workflow and confirms the revisions are useful.
- [ ] Trusted publisher signing and distribution channel chosen before broad public distribution: obtain a code-signing certificate, add a signing stage to `.github/workflows/release.yml` using the existing `-CertificateThumbprint` path in `tools/Build-PortableExe.ps1`, and document the thumbprint and timestamp procedure.
- [ ] Publish a stable release only after reviewing the evidence and remaining limitations; bump to 1.0.0, remove pre-release language that no longer applies, and add upgrade, uninstall and support policy text to the README and release instructions.

## Workbook structure engine (planned)

Review workbook logic locally, with figures never leaving the machine and findings that
are reproducible. Owner first, then everyday Excel users. Evidence and sequence:
[docs/EXCEL-SUPPORT.md](docs/EXCEL-SUPPORT.md#direction-the-structure-engine).

- [x] Real-workbook trial on a private 11-sheet household budget (not committed): 45 s, 37,492-character digest, 45 findings with about 20 stacked-region false alarms. *(completed: 2026-12-09)*
- [ ] Fast and complete: digest the trial workbook in under 5 seconds by replacing the script-block regex evaluators in `ConvertTo-PilotR1C1`; put Findings first and fit the digest to the excerpt budget by trimming sheet detail, never findings. Sanitized synthetic fixture reproducing the trial's shapes added to `tests/`. Code, fixture and tests done 2026-12-09 (fixture 21 s to 2.3 s); stays open until timed on the trial workbook.
- [ ] Regions: split each sheet into blocks with their own header rows before linting; the fixture's stacked-region false alarms drop to zero while the positional-link and fixed-range findings remain.
- [ ] Input, calculation and output map from formula text: sheet flow, circular references, unused inputs, and logic sized to a fixed number of items.
- [ ] Logic compare between two versions of a workbook, reporting formula, range, link and error changes and ignoring value changes.
- [ ] Strict privacy mode: text masked in sample and note rows, a hashed record of exactly what is sent, workbook text framed as untrusted data.
- [ ] Engine as a PowerShell module with Markdown and JSON output and exit codes, verified under PowerShell 7 on a non-Windows platform; then a Claude Code skill over it.

## Later, when justified by user feedback

More templates, collaboration, account roles and additional platforms.

- [x] [non-blocker] Excel workbook reference files, step one: `.xlsx`/`.xlsm` attachments become a local structural digest (headers, note rows, R1C1 formula patterns with ranges, validations, tables, defined names, masked sample rows) sent as the text excerpt, built on System.IO.Compression with no external module. Design note: [docs/EXCEL-SUPPORT.md](docs/EXCEL-SUPPORT.md). *(completed: 2026-12-08)*
- [x] [non-blocker] Excel workbook reference files, step two: deterministic lint pass over the digest (fixed-height ranges, positional links to another sheet, mixed formula columns, typed values among formulas, text in numeric columns, cached error values) appended as a Findings section, with Pester coverage over a synthetic workbook. *(completed: 2026-12-08)*
- [ ] [non-blocker] Excel workbook reference files, step three: the apply-and-iterate loop on a copy of the workbook (machine-readable change list, local apply, re-digest and diff), as its own release. Sequenced after the logic compare in the Workbook structure engine release.
