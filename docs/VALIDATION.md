# 1.0.0-rc.2 validation record

Figures below are as recorded for rc.2. Since then the native suite has grown to 93 tests
(Excel workbook digest and lint, 2026-12-08) and the Windows CI workflow has completed on
GitHub-hosted runners; see [ROADMAP.md](../ROADMAP.md) for the current acceptance gates.
The first rc.3 clean-machine run is recorded in its own section below.

## Saved-key loading correction (2026-10-18)

A user report exposed a security-module autoload failure before model discovery
could read a saved API key. Both discovery dialogs previously used the same
ConvertTo-SecureString path. Saving/reading keys now uses Windows CurrentUser
DPAPI directly, keeping the existing UTF-16/hex ciphertext format. No key
replacement or settings migration is required.

The rebuilt candidate passes **66 native Windows tests** and packaged startup.
New checks cover old/new ciphertext interoperability, a fresh runspace without
security cmdlets, and malformed-key errors. Both actual native discovery-dialog
tests now use saved encrypted keys rather than session keys. The exact owner's
module-resolution environment was not reproduced by the minimal compiled probe;
the corrected path removes that module dependency.

UI Automation then exercised both buttons in the **actual rebuilt EXE** using
an existing encrypted Anthropic credential in an isolated data directory.
Load models returned 14 IDs; Check available models now completed successfully.
Only metadata was requested (zero prompts); the owner's settings hash was unchanged
and encrypted fixture copies were removed. Evidence:
`build/credential-packaged-discovery.json`.

## Prior rc.2 local verification baseline

- Native Windows PowerShell 5.1: **63 passed, 0 failed**.
- Linux PowerShell 7.6: **51 passed, 0 failed**; twelve Windows UI tests excluded.
- Tests cover existing provider/workflow/persistence behavior plus separate role
  routing, old settings/session migration, catalog metadata/cache/backoff, explicit
  paid opt-in, repeated comparisons, per-run/monthly ceilings and pre-dispatch
  persistent reservations. Unknown/interrupted/server-error liability is retained.
- Real WPF controls execute HTTP-backed comparisons, refuse a failing candidate,
  accept a qualifying controlled result for one role and roll back. Active-session
  model choices survive adoption. Pins, expired evidence, changed prices/capabilities
  and changed baselines block acceptance. Test discovery/container errors fail the runner.

Evidence: `build/model-windows-final-tests.txt` and `build/model-headless-final-tests.txt`.
The portable build reruns the native suite and records its count in package.json.

## Live discovery and independent role routing

Live metadata returned 14 Anthropic model IDs and 139 OpenAI IDs for the tested
accounts. These counts describe availability at the recorded check, not universal
access or generation support for every listed model.

Actual final-source desktop Refine -> Answer -> reopen passed with independent models:

| Provider | Refinement | Answer | Result |
| --- | --- | --- | --- |
| Anthropic | claude-sonnet-5-5 | claude-opus-5-5 | Passed |
| OpenAI | gpt-5-mini | gpt-5.4-mini | Passed |

The final desktop check used about $0.01705 in estimated generation cost. Synthetic
public prompts were used, original requests survived and saved answers were restored.
Evidence: `build/model-live/desktop-final/desktop-acceptance.json`.

## Live comparative evaluation

Each role completed twelve synthetic tasks with three repetitions:

- Answer: 36 paired tasks, 73 requests including the probe; about $0.05225.
- Refinement: 36 paired tasks, 181 requests including fixed-model downstream
  answers, original-request controls and the probe; about $0.33233.
- Both returned **Keep current**. The answer candidate was cheaper/faster but
  failed strict output checks more often. Failed tasks/actual outputs are retained.
  Exact checks include capitalization and punctuation; these results do not establish
  that a model is generally superior or inferior for real work.

These full comparisons preceded the final correction that retains uncertain HTTP
server-error spending and the addition of per-call request IDs/token counts. Their exact tested core/engine/corpus is archived in
`build/model-live/source`, with reports under `build/model-live/data/models/evaluations`.
Their acceptance fingerprints are intentionally stale against the final core. The
successful request path is unchanged. The final source passed the complete local
suite (including this failure path) and the live desktop check above. A final live
comparison preflight captured usage and request ID, then stopped after one request
at its $0.005 ceiling with no recommendation. Evidence: `build/model-live/final-preflight.json`.

Owner settings hashes matched before/after isolated verification. Encrypted key
copies were removed from owned fixtures after use. No real user session prompt was
sent, no default was promoted in owner settings and no scheduled task was installed.

## rc.3 clean-machine run 1 (2026-12-09)

Artifact: `Prompt_Pilot-1.0.0-rc.3-win-x64.zip`, SHA-256
`13b4bd45dc4335913d67d75e9b26a801dbbbe02550fdf377430aee1e4f55af70`, the same file
published as the v1.0.0-rc.3 pre-release. Hosted Windows CI passed on its commit
(928ffc2) before publication.

Environment: a freshly installed Hyper-V guest, Windows 10 Pro 22H2, no developer
modules, local administrator account, 100% display scaling, ZIP extracted to a path
without spaces. The ZIP was copied in from the host rather than downloaded.

| Check | Result |
| --- | --- |
| SHA-256 matches the published `.sha256` | Passed |
| First launch from **Start Prompt Pilot.cmd** | Passed |
| Key setup, Anthropic `claude-sonnet-5-5` | Passed |
| Refine, Compare, Answer workflow | Passed; tester did not get stuck |
| Short-request test | Not recorded |
| SmartScreen prompt | Not shown; not meaningful here (see below) |

Tester's judgement: the refined prompt was better formatted and more thorough than the
original. Answer quality and willingness to reuse were not recorded.

The missing SmartScreen prompt is expected for this run and is not evidence about
downloaded copies: a file copied into the guest by Hyper-V carries no Mark of the Web,
so SmartScreen never evaluates it. A browser download is needed to observe that path.

Not covered by this run, and still required by the clean-machine gate: a second
machine, Windows 11, a non-admin user, a path containing spaces, redirected or OneDrive
AppData, 125/150/200% scaling, cancellation, session restore and upgrade from rc.1
and rc.2 data directories. The tester was the maintainer, so this is not external
beta evidence.

## Distribution and remaining acceptance

The optional discovery-only scheduled task passed **WhatIf** validation, which is
not proof of a registered task executing later. Native artifacts are unsigned unless
built with a supplied signing certificate. Fresh-profile compiled startup and final
ZIP/checksum/launcher evidence are retained under build/ and the package manifest.
Windows UI Automation also opened the Models dialog in the actual compiled EXE,
verified paid evaluations were initially off and closed its isolated test process.

Hosted Windows CI now runs on every push to main. Full clean Windows
installation/upgrade acceptance, broader beta usefulness, trusted signing/public
distribution and GitHub Models live acceptance remain open in ROADMAP.md. No stable
public release is claimed.
