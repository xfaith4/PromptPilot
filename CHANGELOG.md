# Changelog

## Unreleased

- Workbook digests are about ten times faster: the A1-to-R1C1 formula conversion is one
  precompiled regex pass with no script-block evaluators, and cells are read inline. A
  synthetic 11-sheet, 5,600-formula workbook went from 21 s to about 2.5 s (PowerShell 7
  and 5.1). A range starting at its own cell (`A1:B2` in A1) now converts correctly.
- The **Findings** section now comes first, and the digest fits the excerpt limit by
  trimming sheet detail level by level (sample rows, then notes, validations and formula
  patterns, then everything but sheet facts) with a note saying what was trimmed.
  Findings are never trimmed.

## 1.0.0-rc.3

- Excel workbooks (`.xlsx`, `.xlsm`) can be attached as reference files. The app reads
  the file locally with no Excel installation or extra module and sends a structural
  digest (headers, note rows, R1C1 formula patterns with ranges, validations, tables,
  defined names, masked sample rows) instead of cell data, inside the existing
  20,000-character excerpt limit. New shared component `PromptPilot.Workbook.ps1`.
- Workbook digests end with a deterministic **Findings** section computed locally before
  any model call: fixed-height ranges, row-by-row links to another sheet by position,
  columns mixing formula patterns or holding typed values inside a formula range, text
  among numbers, and cached error values. Findings name sheets, ranges and R1C1 patterns,
  never amounts. The reference-file summary reports how many issues were flagged.

## 1.0.0-rc.2

- Saved-key loading correction (2026-10-18): use CurrentUser DPAPI directly,
  preserving existing encrypted keys while avoiding security-module autoload
  failures in model discovery and other credential-backed actions.
- Current-product offline web/portfolio demonstration replaces the obsolete
  five-step presentation, with curated samples and explicit validation boundaries.

- Independent refinement/answer defaults and explicit pins; older choices migrate
  without changing the model in restored sessions.
- Cached weekly model discovery, manual checks and optional discovery-only Windows task tooling.
- Budgeted, repeated model comparisons using twelve controlled tasks per role,
  fixed downstream answers and original-request controls for refinement.
- Persistent per-request spend reservations and per-run/monthly evaluation ceilings.
- Explainable recommendations, freshness/model/pricing/capability fingerprints,
  explicit adoption for future sessions, audit history and rollback.
- Native model-management window, evidence inspection, cancellation and user-request
  priority over automatic discovery. Paid comparisons are initially disabled.

## 1.0.0-rc.1

- One cancellable background engine for refinement, answers, model discovery and real provider connection tests.
- Correct direct Anthropic model IDs and migrate legacy GitHub configuration to GitHub Models.
- Sourced model pricing, explicit unknown/custom rates, bounded output/iterations and per-run budget checks.
- Complete local session autosave, crash/restart recovery, revision history, highlighted comparison and Markdown export.
- Text-file inclusion with an explicit preview and size/encoding limits.
- Coding, investigation and general profiles that keep the original request authoritative and avoid assumed stacks.
- Updated desktop layout, keyboard shortcuts, single-instance activation and one-click restart launcher.
- Credential-redacted diagnostic logs, managed retention and atomic settings/session backups.
- Windows tests, synthetic evaluation corpus, live acceptance tools and portable artifact smoke verification.

Release-candidate status remains until the external acceptance gates in ROADMAP.md are cleared.
