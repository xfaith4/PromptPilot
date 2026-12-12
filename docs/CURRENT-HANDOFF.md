# PromptPilot — Current Handoff

> Active operational context only. Newest entry first.

## 2026-12-09 — Workbook engine item 1: fast R1C1 conversion, Findings first with budget trimming, trial-shaped fixture (Workbook engine item 2 (Regions) next)

- **Did:** PromptPilot.Workbook.ps1: ConvertTo-PilotR1C1 is one precompiled named-group regex walked with a StringBuilder (no script blocks); Read-PilotWorksheet reads cells inline; Findings first; Get-PilotWorkbookDigest -MaxCharacters trims sheet detail by level 0-5, returns DetailLevel; Read-PilotWorkbookAttachment passes the limit. tests/TestHelpers.ps1: Write-PilotTestXlsx and New-PilotTrialShapeWorkbook (11 sheets, 5,613 per-cell formulas). tests/Workbook.Tests.ps1: +4 R1C1 cases, Findings-first test, 6 fixture tests (time ceiling 12 s, false-alarm baseline 8). Prompt_Pilot.Wpf.ps1 summary text. README, CHANGELOG (Unreleased), docs/EXCEL-SUPPORT.md, ROADMAP item 1 annotated, not checked. All uncommitted.
- **Verified:** pwsh -STA tests/Invoke-Tests.ps1: 103 passed. Headless: 88 passed, 15 not run (WindowsUI). Fixture digest 21.4 s -> 2.3 s (pwsh 7), 2.5 s (PS 5.1). New converter differential vs HEAD over 75 edge cases: 1 difference, an old bug (range starting at its own cell), now tested. Digest text byte-identical to the old version before reordering. Invoke-ScriptAnalyzer -Severity Warning,Error: Workbook.ps1 and Workbook.Tests.ps1 clean; TestHelpers one new ShouldProcess note matching the existing helper. Build-PortableExe -SkipTests: packaged startup passed. NOT verified: under 5 s on the real trial workbook (file not found on this machine).
- **Progress:** Roadmap progress refreshed (no change): 45/57 items done, phases 0/0, 12 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; suite green, but work is uncommitted and item 1 stays open until timed on the trial workbook
- **Next:** Owner times the trial workbook (one-liner in the report); if under 5 s, check item 1. Then Workbook engine item 2 (Regions): split sheets into blocks with their own header rows; the fixture false-alarm test goes from 8 to 0.
- **Owner:** Commit/push approval for this run and the earlier docs/roadmap changes; time the trial workbook; confirm engine plan order

## 2026-12-09 — Ran the workbook digest on a real workbook and planned the Workbook structure engine release (Workbook structure engine next)

- **Did:** Read-only trial of Get-PilotWorkbookDigest on the owner's private 11-sheet household budget (outside the repo; output in ignored build/real-trial; source hash unchanged). docs/EXCEL-SUPPORT.md: Real-workbook trial and Direction sections. ROADMAP.md: new Workbook structure engine (planned) release with the trial checked and six open items; step three re-sequenced after logic compare. Uncommitted; local commit 250c733 still unpushed.
- **Verified:** Digest 45 s with or without lint; 37,492 chars (excerpt limit 20,000, Findings last so truncated first); 45 findings, about 15 real and about 20 stacked-region false alarms by manual reading; ConvertTo-PilotR1C1 measured at 5.7 ms per call. No code changed, no tests run.
- **Progress:** Roadmap progress appended: 45/57 items done, phases 0/0, 12 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; docs and roadmap only
- **Next:** Workbook engine item 1: add a sanitized synthetic fixture reproducing the trial shapes (stacked regions, hand-wired offsets, three-item logic), then rewrite the ConvertTo-PilotR1C1 evaluators without script blocks and move Findings first with budget-aware trimming; target under 5 s on the trial workbook.
- **Owner:** Push approval for 250c733 and the roadmap/docs changes; confirm the engine plan order

## 2026-12-09 — Recorded the first rc.3 clean-machine run in VALIDATION.md (External release acceptance next)

- **Did:** docs/VALIDATION.md: new section rc.3 clean-machine run 1 (Win10 Pro 22H2 Hyper-V guest, admin, 100% scaling, no-space path; hash, launch, Anthropic key, Refine/Compare/Answer passed; short-request test and answer-quality fields not recorded; SmartScreen absence explained as no Mark of the Web from Copy-VMFile); stale hosted-CI sentence corrected. Roadmap clean-machine gate left unchecked.
- **Verified:** Owner-reported checklist results from the VM run; no code changed, no tests run.
- **Progress:** Roadmap progress refreshed (no change): 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; docs-only commit on main, not pushed
- **Next:** Revert PromptPilot-Win10 to checkpoint fresh and run the remaining matrix: non-admin user, path with spaces, 150% scaling, browser download of the release ZIP (SmartScreen), cancellation and session restore, rc.2 data-directory upgrade. Then a Windows 11 machine.
- **Owner:** Push approval for the validation commit; send the release link and checklist to the friend

## 2026-12-09 — Committed and pushed rc.3, published the v1.0.0-rc.3 pre-release, staged the VM for acceptance (External release acceptance next)

- **Did:** Commit 928ffc2 (rc.3 bump and docs/FIRST-RUN-CHECKLIST.md) pushed to main. Published GitHub pre-release v1.0.0-rc.3 at 928ffc2 with the locally built ZIP and .sha256 (notes in ignored build/rc3-release-notes.md). Hyper-V: checkpoint fresh on PromptPilot-Win10 after owner login; ZIP, .sha256 and checklist copied to C:\Users\Public\Downloads\PromptPilot-rc3 in the guest.
- **Verified:** Windows product checks run 48404458294 on 928ffc2: success (tests, portable build and smoke). GitHub asset digest sha256:13b4bd45...5af70 equals the local build hash. VM integration services all OK. Not verified: the guest run itself; the owner is performing it interactively.
- **Progress:** Roadmap progress appended: 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; main clean at 928ffc2 apart from this handoff update
- **Next:** Collect the owner VM report (FIRST-RUN-CHECKLIST template plus RELEASE.md acceptance items) and record it in docs/VALIDATION.md; then send the release link and checklist to the external tester. Revert to checkpoint fresh before each further scenario (non-admin user, scaling, rc.2 upgrade).
- **Owner:** Run the checklist in the VM and paste the report; send the release to the friend when satisfied

## 2026-12-09 — Chose rc.3 from HEAD for acceptance, bumped the version and built the package (External release acceptance next)

- **Did:** Owner delegated the build choice; chose a new 1.0.0-rc.3 from HEAD over the published rc.2 (which lacks the Excel work). data/product.json version 1.0.0-rc.3, fileVersion 1.0.0.2; CHANGELOG Unreleased renamed 1.0.0-rc.3; README, docs/README.md, docs/RELEASE.md, SECURITY.md version references updated. docs/demo.html, docs/index.html, docs/DEMO.md and docs/VALIDATION.md left at rc.2 because they describe dated rc.2 captures and evidence. Built dist/Prompt_Pilot-1.0.0-rc.3-win-x64.zip (SHA-256 13b4bd45dc4335913d67d75e9b26a801dbbbe02550fdf377430aee1e4f55af70). All uncommitted on main, together with docs/FIRST-RUN-CHECKLIST.md.
- **Verified:** powershell.exe tools/Build-PortableExe.ps1 (full, with tests): exit 0, Windows suite 93 passed 0 failed, packaged startup Passed, NotSigned; Get-FileHash matches the .sha256 file; package.json reports 1.0.0-rc.3 / 1.0.0.2. Not verified: clean-machine run, GitHub release publication, Windows CI on the bump.
- **Progress:** Roadmap progress refreshed (no change): 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; build green, changes uncommitted and unpushed
- **Next:** Owner confirms VM setup is finished; then Checkpoint-VM PromptPilot-Win10 -SnapshotName fresh, Copy-VMFile the rc.3 ZIP into the guest, run docs/FIRST-RUN-CHECKLIST.md and the RELEASE.md acceptance list, record in docs/VALIDATION.md.
- **Owner:** Commit and push the rc.3 bump and checklist; approve publishing v1.0.0-rc.3 as a GitHub pre-release so the friend can download it; confirm VM OOBE is finished

## 2026-12-09 — Wrote the first-run checklist for external testers (External release acceptance next)

- **Did:** docs/FIRST-RUN-CHECKLIST.md (new: download and hash check, first launch and SmartScreen, key setup and short-request test, refine/compare/answer at a 0.25 USD budget, optional scenario extras, plain-text report template); linked from docs/README.md and the beta line of docs/RELEASE.md. Uncommitted on main. Drift found: main is pushed (origin/main = 61834c0); the VM is Off with a 10.6 GB VHDX and no fresh checkpoint; published v1.0.0-rc.2 (2026-10-18) is 7 commits behind HEAD and lacks the Excel features, and the local dist rc.2 ZIP was built from pre-commit lint code, so neither ZIP matches HEAD.
- **Verified:** Log fallback path checked against Prompt_Pilot.Wpf.ps1:59; fenced blocks declare languages; markdownlint binary not installed (heuristics only). No code changed, no tests or build run.
- **Progress:** Roadmap progress refreshed (no change): 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; docs-only, uncommitted
- **Next:** Owner picks the build under test (published rc.2, or bump data/product.json to 1.0.0-rc.3 and rebuild from HEAD). Then Checkpoint-VM PromptPilot-Win10 -SnapshotName fresh, Copy-VMFile the ZIP into the guest, and run docs/FIRST-RUN-CHECKLIST.md plus the RELEASE.md acceptance list there.
- **Owner:** Confirm VM OOBE is finished; choose rc.2 as published vs a new rc.3 from HEAD; commit the checklist; send it to the friend

## 2026-12-09 — Created the Hyper-V clean-machine VM for Windows 10 acceptance (External release acceptance next)

- **Did:** Local VM PromptPilot-Win10 under F:\Hyper-V (Gen 2, 2 vCPU, 2-6 GB dynamic memory, 64 GB dynamic VHDX, Default Switch, TPM and Secure Boot on, standard checkpoints, automatic checkpoints off, Guest Service Interface on) booted from a Windows 10 build 19041 multi-edition ISO already on disk. Nothing in the repository changed; the VM is host infrastructure, not a committed artifact. Earlier this run: commit 61834c0 (external review record, roadmap gate refresh, README idea section).
- **Verified:** Get-VM shows the VM Running with the expected settings; VHDX is dynamic at 4 MB on disk. Windows installation and OOBE not yet performed; no Prompt Pilot test has run in it.
- **Progress:** Roadmap progress appended: 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; main is clean at 61834c0 and not yet pushed
- **Next:** Owner completes Windows 10 Pro setup and OOBE in the VM console (offline account, no key). Then: Checkpoint-VM PromptPilot-Win10 -SnapshotName fresh; build or download the rc.2 ZIP; Copy-VMFile it into the guest; run the RELEASE.md Public release acceptance list; record results in docs/VALIDATION.md.
- **Owner:** Click through Windows setup in the VM; push main when ready; choose when to hand the release to the friend

## 2026-12-09 — Committed the external review record, roadmap gate refresh and README idea statement to main (External release acceptance next)

- **Did:** One commit on main containing docs/Distribution-readiness-assessment.md (new), ROADMAP.md, README.md, docs/README.md, docs/RELEASE.md, docs/VALIDATION.md and the handoff/progress files. Owner approved the README wording as written.
- **Verified:** Heuristic markdownlint checks from the earlier entries; no code changed, no tests run. Push and Windows CI not yet confirmed at the time of writing.
- **Progress:** Roadmap progress refreshed (no change): 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; docs-only commit
- **Next:** Clean-machine acceptance: the owner can provide a local VM, and intends to hand the repo or release ZIP to a friend for a first-clone or first-download experience report. Prepare a short first-run checklist the friend can follow and report against.
- **Owner:** Choose VM, friend, or both for the first external first-run test

## 2026-12-08 — Added the collaboration-and-communication statement to the README (External release acceptance next)

- **Did:** README.md: new section "The idea behind it" between the intro paragraph and "Why Prompt Pilot", stating that most agent failures are communication failures between person and model and between models, and that refining the brief is an act of trust fixable from the human side. No project names. Uncommitted, alongside the earlier docs changes from this session.
- **Verified:** Heuristic MD022 check on README.md: clean. No code changed; no tests run.
- **Progress:** Roadmap progress refreshed (no change): 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; docs-only, uncommitted
- **Next:** Owner reviews wording and commits with the other docs changes; then the GitHub Models External gate.
- **Owner:** Wording approval and commit

## 2026-12-08 — Reformatted the external distribution-readiness review as a dated input artifact and applied its sound items to the roadmap and release docs (External release acceptance next)

- **Did:** docs/Distribution-readiness-assessment.md: restructured (metadata table, proper headings, lists, numbered promotion sequence) with the reviewer text kept as received plus a Maintainer notes section recording verified corrections and what was or was not adopted. ROADMAP.md: section 4 CI line updated; CI External gate checked (completed 2026-12-09, five successful windows-latest runs through d4a43ae); clean-machine gate expanded with the Windows scenario matrix and rc.1/rc.2 upgrade; signing gate reworded to certificate plus release.yml stage using the existing -CertificateThumbprint path; stable gate gains version bump and upgrade/uninstall/support policy text; link to the review added. docs/RELEASE.md: redirected AppData and rc.1/rc.2 upgrade added to acceptance; catalog refresh made an every-release step. docs/VALIDATION.md: dated note that the suite is now 93 tests. docs/README.md: index link to the review. All uncommitted on main.
- **Verified:** Heuristic markdownlint pass (MD022, MD040, MD060) over the five edited Markdown files: clean. No code changed, so no tests or build were run. markdownlint binary not installed.
- **Progress:** Roadmap progress appended: 44/50 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; docs-only changes, uncommitted
- **Next:** Owner reviews the diff and commits (suggested: docs: Record external distribution review and refresh release gates). Then the first open External gate: resolve GitHub Models live catalog response and verify generation.
- **Owner:** Commit approval for the docs changes; the open External gates (GitHub Models, clean machines, beta cohort, certificate) all need owner action

## 2026-12-08 — Reviewed docs/Distribution-readiness-assessment.md against the roadmap and repository evidence (External release acceptance next)

- **Did:** No code or roadmap changes. Findings: hosted Windows CI has five successful runs on windows-latest including current HEAD d4a43ae (2026-12-09 UTC), so the roadmap External gate for CI and the section 4 note "hosted execution awaits a push" are stale; Build-PortableExe.ps1 already supports -CertificateThumbprint signing with timestamping, only the certificate and a release.yml signing stage are missing; VALIDATION.md still cites 66 native tests (93 now). Assessment blocking gates otherwise match the open External gates. Sound additions not yet in the roadmap: Windows scenario matrix (non-admin, redirected AppData, spaces in paths, 125/150/200 percent scaling) folded into clean-machine acceptance; rc.1/rc.2 upgrade with preserved settings; upgrade/uninstall and support policy text; pricing catalog refresh as a RELEASE.md checklist step. Weak or not actionable: installer before 1.0, export opt-in sharing controls, VirusTotal, community-surface remarks.
- **Verified:** gh run list for windows.yml: 5 successes, latest d4a43ae; gh release list: v1.0.0-rc.2 pre-release only; release.yml has never run; origin/main equals local main. Nothing executed or built.
- **Progress:** Roadmap progress appended: 43/50 items done, phases 0/0, 7 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; working tree clean apart from the untracked assessment doc
- **Next:** If the owner agrees: check the CI External gate in ROADMAP.md, fix the section 4 wording, fold the Windows scenario matrix into the clean-machine gate, add a release-signing stage item, add the catalog refresh step to docs/RELEASE.md, update the 66-test figure in docs/VALIDATION.md, then decide whether to commit or discard the assessment doc.
- **Owner:** Decision on adopting the proposed roadmap edits and whether docs/Distribution-readiness-assessment.md is kept in the repo

## 2026-12-08 — Implemented the deterministic workbook lint pass (Later step two) (Later: Excel step three (apply-and-iterate loop) next)

- **Did:** PromptPilot.Workbook.ps1: Get-PilotWorkbookLint and ConvertTo-PilotWorkbookFinding (rules fixed-rows, positional-link, mixed-formulas, typed-over-formulas, text-in-numbers, errors), Findings section appended to the digest, -Lint/-MaxFindings parameters, FindingCount returned; Read-PilotWorksheet now records the R1C1 pattern on every formula cell including shared-formula children and marks t=e cells as Kind error; Get-PilotHeaderRow shared by digest and lint. Prompt_Pilot.Wpf.ps1 preview summary reports the finding count. tests/TestHelpers.ps1: New-PilotTestWorkbook -WithLintSheet adds a Budget sheet with one of each smell; tests/Workbook.Tests.ps1: 7 new tests. README, CHANGELOG Unreleased, ROADMAP (step two checked, step three apply-and-iterate loop opened), docs/EXCEL-SUPPORT.md status note. All uncommitted on main.
- **Verified:** pwsh -STA tests/Invoke-Tests.ps1: 93 passed, 0 failed (one earlier run hung in Models.Tests when three pwsh hosts ran concurrently; passed when run alone). Headless: 78 passed. Windows PowerShell 5.1 smoke: 3 sheets, 17 formulas, 7 findings. Invoke-ScriptAnalyzer on PromptPilot.Workbook.ps1 and tests/Workbook.Tests.ps1: 0 findings. tools/Build-PortableExe.ps1 -SkipTests: packaged startup passed (run before the function rename; rename covered by the later test run). Not verified: a real Excel-saved workbook, markdownlint binary (heuristics only), live provider run with findings attached, Windows CI (main still 3 commits ahead of origin, now plus uncommitted work).
- **Progress:** Roadmap progress appended: 43/50 items done, phases 0/0, 7 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; all checks green, but eight files are uncommitted on main and nothing is pushed
- **Next:** Owner reviews and commits the lint pass (git add the eight modified files), pushes main so .github/workflows/windows.yml runs, and tries the digest plus Findings on a real workbook. Engineering after that: roadmap Later step three, the apply-and-iterate loop, which needs an owner decision on ImportExcel vs raw OOXML writing.
- **Owner:** Commit and push approval; real-workbook trial; decision on how step three writes workbook copies (ImportExcel dependency vs raw OOXML)

## 2026-12-08 — Committed Excel workbook digest implementation to main (Later: Excel step two (lint pass) next)

- **Did:** Commit f4aab96 on main: PromptPilot.Workbook.ps1, tests/Workbook.Tests.ps1, Core/WPF/XAML routing and hints, Build-PortableExe staging, README, CHANGELOG Unreleased, ROADMAP step one checked. Docs commit 1296fc2 preceded it. Working tree clean apart from untracked .claude/state and a desktop shortcut, neither for commit.
- **Verified:** Same evidence as the previous entry (86/86 STA Pester, 71 headless, PS 5.1 smoke, analyzer clean, portable build passed); nothing re-run after the commit. Not pushed; Windows CI has not run on these commits.
- **Progress:** Roadmap progress appended: 42/49 items done, phases 0/0, 7 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; main is committed and clean, CI pending push
- **Next:** Push main so .github/workflows/windows.yml runs, then try the digest on a real Excel-saved workbook; afterwards roadmap Later step two: deterministic lint pass over the digest (hard row references, mixed formula columns, text in numeric columns)
- **Owner:** Push approval; real-workbook trial of the digest

## 2026-12-08 — Implemented Excel workbook digest attachments (Later step one) (Later: Excel step two (lint pass) next)

- **Did:** New PromptPilot.Workbook.ps1 (raw OOXML digest: sheets, headers, note rows, R1C1 formula patterns with ranges, validations, tables, defined names, masked sample rows; dot-sourced from Core). Read-PilotAttachment routes .xlsx/.xlsm with an 8 MB cap; browse filter, preview summary, XAML hint, Build-PortableExe staging, parse-check list, README Reference files, CHANGELOG Unreleased, ROADMAP bullet split into done step one and open step two. tests/Workbook.Tests.ps1 and New-PilotTestWorkbook in tests/TestHelpers.ps1 (synthetic workbook, no binary). Docs commit 1296fc2 landed earlier; the implementation is uncommitted.
- **Verified:** pwsh -STA tests/Invoke-Tests.ps1: 86 passed, 0 failed. Headless run: 71 passed. Windows PowerShell 5.1 smoke of the digest and Read-PilotAttachment: passed. Invoke-ScriptAnalyzer on PromptPilot.Workbook.ps1 and tests/Workbook.Tests.ps1: 0 findings. tools/Build-PortableExe.ps1 -SkipTests: built and packaged startup passed, Workbook.ps1 staged. Not verified: a real multi-sheet workbook from Excel (only the synthetic fixture), markdownlint binary not installed (heuristic checks only), live provider run with a digest attached.
- **Progress:** Roadmap progress appended: 42/49 items done, phases 0/0, 7 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; all checks green, but nine source/doc files plus two new files are uncommitted on main
- **Next:** Owner reviews and commits the implementation (git add PromptPilot.Workbook.ps1 tests/Workbook.Tests.ps1 and the nine modified files), then pushes so the Windows CI workflow runs; afterwards step two: deterministic lint pass over the digest
- **Owner:** Review and commit approval for the Excel digest implementation; try it on a real workbook

## 2026-12-08 — Resumed from handoff; verified Excel design note lint, no code changes (Later: Excel digest attachment next)

- **Did:** No files changed. Checked docs/EXCEL-SUPPORT.md against the house markdownlint rules (fence language, table delimiters, heading spacing) by grep since no markdownlint binary is installed.
- **Verified:** Fence at line 58 tagged text, 0 unspaced table rows, 0 headings without surrounding blank lines. HEAD still ab50768; uncommitted files match prior entry. Untracked .claude/state/ is hook state, not for commit. Nothing else run.
- **Progress:** Roadmap progress refreshed (no change): 41/48 items done, phases 0/0, 7 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; nothing changed, but the Next step needs two owner decisions first
- **Next:** After the owner decides commit scope and ImportExcel vs raw OOXML: add .xlsx branch to Read-PilotAttachment in PromptPilot.Core.ps1 (~line 430), extend the OpenFileDialog filter in Prompt_Pilot.Wpf.ps1 (~line 681), add a synthetic test workbook under tests/ with Pester
- **Owner:** Commit docs/EXCEL-SUPPORT.md and the ROADMAP.md bullet? ImportExcel module dependency vs raw OOXML parsing for the portable EXE?

## 2026-12-08 — Recorded Excel support assessment as a feature design note (Later: Excel digest attachment next)

- **Did:** Created docs/EXCEL-SUPPORT.md (assessment text, private paths removed); added one [non-blocker] bullet under ROADMAP.md "Later" linking it. No code changes.
- **Verified:** Fence and heading checks on the note passed by inspection; markdownlint not run. Nothing committed.
- **Progress:** Roadmap progress appended: 41/48 items done, phases 0/0, 7 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; documentation only, uncommitted
- **Next:** the owner decides whether to commit the note and roadmap bullet; then implement the .xlsx digest branch in Read-PilotAttachment with a synthetic test workbook under tests/
- **Owner:** Commit approval and ImportExcel vs raw OOXML decision

## 2026-12-08 — Assessment: Excel (.xlsx) support gap in Prompt Pilot reference files (Later: Excel digest attachment next)

- **Did:** No repo changes. Analysed attachment contract (Prompt_Pilot.Wpf.ps1:681 filter list; PromptPilot.Core.ps1:430 Read-PilotAttachment; 20k-char excerpt, 64k total) and provider catalog (data/pricing.json: gpt-5.4-mini, gpt-5-mini, claude-sonnet-5-5, claude-opus-5-5; plain chat/messages calls, no tool use). Prototyped a deduplicated workbook digest with ImportExcel (FormulaR1C1 grouping) in the session scratchpad (Get-WorkbookDigest.ps1); recommended digest-as-excerpt as the first integration step, provider code-execution as a later tier.
- **Verified:** Digest prototype on an 11-sheet, ~3,900-formula household budget workbook produced 10,468 characters, within the 20,000-character excerpt limit. Not verified: any app change; pip install of openpyxl was blocked by the permission classifier so ImportExcel 7.8.10 was used instead.
- **Progress:** Roadmap progress appended: 41/47 items done, phases 0/0, 6 open-items left -> docs/ROADMAP-PROGRESS.md
- **Safe to proceed:** yes; analysis only, nothing uncommitted except a pre-existing untracked .lnk shortcut
- **Next:** If the owner approves: add an .xlsx branch to Read-PilotAttachment that emits the digest (sheet inventory, headers, R1C1 formula patterns, validations, optional value snapshot with amount masking) and extend the OpenFileDialog filter; decide ImportExcel vs raw OOXML parsing for the portable EXE
- **Owner:** the owner decides whether Excel support enters the roadmap (digest-only vs read-write iteration loop)
