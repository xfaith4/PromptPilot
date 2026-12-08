# PromptPilot — Current Handoff

> Active operational context only. Newest entry first.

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
