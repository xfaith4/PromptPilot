# Excel workbook support: feature design note

> Recorded 2026-12-08 from an assessment session. The text below is the assessment as
> written, kept as the reference description of the feature Prompt Pilot should grow into.
> Local file paths were removed; the workbook used for the test is a private household
> finance file and is not part of the repository.

## Summary

The gap is real, and the cheapest fix fits the app's existing design: parse the workbook
locally into a compact structural digest and send that as the text excerpt. The idea was
tested on a real 11-sheet workbook and works within current limits.

## What the app has today, and what an agent can actually use

Prompt Pilot sends plain chat requests to OpenAI (gpt-5.4-mini default, gpt-5-mini) and
Anthropic (claude-sonnet-5-5, claude-opus-5-5) with no tool use and no file upload.
Attachments go through `Read-PilotAttachment` in `PromptPilot.Core.ps1`, which only accepts
UTF-8 text, caps the excerpt at 20,000 characters and the whole request at 64,000. The browse
filter in `Prompt_Pilot.Wpf.ps1` does not list `.xlsx`. A naive dump of the test workbook is
44 KB, so even a text conversion would be truncated.

There are three tiers of Excel capability available to an agent, in rising cost:

- **Local parsing, zero API cost.** On Windows the ImportExcel module (EPPlus underneath, no
  Excel install needed) reads values, formulas, R1C1 formulas, data validations, conditional
  formats, tables and names. Python's equivalent is openpyxl plus pandas. For the portable
  EXE, a dependency-free path exists too: `.xlsx` is a zip of XML, and Excel already stores
  filled-down formulas once as "shared formulas" with a range.
- **Provider-hosted code execution.** Anthropic's Files API plus the code execution tool, or
  the Agent Skills container with the xlsx skill, lets the model run openpyxl in a sandbox and
  return a modified workbook. OpenAI's equivalent is Code Interpreter. This is the real
  read-write path, but it requires a multi-turn tool loop and file download, which the app's
  plain REST client does not have.
- **Full agents** such as Managed Agents or the Agent SDK. Overkill here.

The model does not need the raw file. It needs the structure: what each sheet is for, what
the headers are, which formula patterns exist, and which cells are inputs. A digest was
prototyped in PowerShell. The test workbook's 11 sheets and roughly 3,900 formulas collapsed
to this:

| Representation | Size | Fits 20k excerpt? |
| --- | --- | --- |
| Raw cell dump (first 45 rows per sheet) | 44 KB | No |
| Deduplicated digest (R1C1 patterns, headers, validations) | 10,468 chars, about 3k tokens | Yes, with room for a value snapshot |

At the catalog rates in `data/pricing.json`, one digest costs roughly half a cent of input on
Sonnet 5.5 and a fifth of a cent on gpt-5.4-mini. Iterating ten rounds is still under a
dollar. The digest prototype groups formulas by column and R1C1 form, emits the header row,
the author's note rows, and each sheet's data validations.

## The refinement prompt for this kind of workbook

A user's draft would be something like "here's my budget spreadsheet, how can I make it
better?". With the digest attached, the refined prompt Prompt Pilot should produce looks
like this:

```text
You are reviewing a household finance workbook for its owner, who is working
through a debt-reduction plan. The attached digest lists every sheet, its header
row, the author's own notes, every distinct formula pattern with the range it
fills, and the dropdown validations. Treat the author's conventions as fixed:
keep sheet names, header names, the "Input needed" / "Not entered" status
strings, and the Accounts -> Debt Plan -> Monthly Summary flow.

Goal: make the workbook more reliable and more useful without redesigning it.

Review in this order and report only what you find:
1. Fragility: cross-sheet references to fixed rows (Debt Plan pulls Accounts
   by row number), fixed ranges such as Transactions rows 9:1008, text status
   strings sitting in numeric columns, and any column where one formula differs
   from its neighbours.
2. Missing instruments: no Excel Tables or named ranges, no month-over-month
   view, no chart, no freeze panes, no protected input cells.
3. Growth: the next two capabilities this owner will need (actual-vs-plan
   trend, payoff-date sensitivity to an extra payment).

For every recommendation give: the sheet and cell range, the exact formula or
setting to enter, why it matters in one sentence, and how the owner verifies it
worked. Use only functions available in Excel 2016 and later; prefer SUMIFS,
INDEX/MATCH, and structured Tables over XLOOKUP or dynamic arrays. Group the
output as Fix now / Strengthen / Later, then finish with three questions you
would ask the owner before changing anything. Never invent balances or rates;
the digest shows amounts as masked values.
```

The digest already surfaces the specific findings this prompt is fishing for: Debt Plan
references Accounts by hard row numbers, Transactions validates each row against Accounts and
Budget with a 1,000-row formula, Monthly Summary mixes "Input needed" strings into
arithmetic, and only two sheets use Excel Tables. A deterministic lint pass in PowerShell
could flag all of those before any model is called, leaving the model to prioritise and
explain.

## How iteration becomes a stronger product

The loop that turns this into a real tool, each round costing a few thousand tokens:

1. Digest the workbook and run the local lint checks.
2. Refine the prompt with the digest, the lint findings and the user's stated goal.
3. Ask the model for changes in a machine-readable list: sheet, range, formula or value,
   rationale.
4. Apply the changes to a copy, never the original, with ImportExcel. EPPlus can
   recalculate, so `#REF!` and `#NAME?` errors are caught locally.
5. Re-digest, diff against the previous digest, and feed "what changed and what broke" into
   the next round.

Guardrails that matter for finance files: show the diff before applying, mask amounts in the
digest by default, keep every version, and never touch cells the digest marks as inputs
without consent.

For the person who has just started tracking in a one-tab starter sheet, the digest will say
something like one sheet, 30 rows, two formulas, no categories, dates typed as text. The right
move is not a redesign but an intake step of three questions, then a staged growth path where
each stage is one iteration round that keeps their data: categorise and convert to a Table
with monthly SUMIFS, then budget versus actual, then a debt payoff schedule, then a summary
page with status. The test workbook is what the end of that path looks like. A Transactions
register with a Review column that validates against Accounts and Budget is exactly the
pattern a beginner grows into, which makes it a credible template for a "growth path" preset.

## Scope

The digest-as-attachment step stays inside Prompt Pilot's current contract and is a day or
two of work. The apply-and-iterate loop is a new product surface and belongs on the roadmap
as its own release.

## Next engineering step

1. Add an `.xlsx` branch to `Read-PilotAttachment` that emits the digest: sheet inventory,
   header row, author note rows, R1C1 formula patterns with ranges and counts, data
   validations, and an optional value snapshot with amount masking on by default.
2. Extend the OpenFileDialog filter and the README "Reference files" section.
3. Decide between ImportExcel (prototype speed) and raw OOXML parsing (zero dependencies for
   the portable EXE).
4. Add a deterministic lint pass and Pester tests over a small synthetic workbook committed
   under `tests/`.

Status (2026-12-08): steps 1 to 4 are implemented in `PromptPilot.Workbook.ps1` with raw
OOXML parsing. The lint pass (`Get-PilotWorkbookLint`) flags fixed-height ranges,
positional links to another sheet, mixed formula columns, typed values inside a formula
range, text among numbers and cached error values; the synthetic fixture lives in
`tests/TestHelpers.ps1` (`New-PilotTestWorkbook -WithLintSheet`). The apply-and-iterate
loop remains open on the roadmap as its own release.

## Real-workbook trial (2026-12-09)

First run against a real Excel-saved workbook: a private household budget and debt-payoff
file, 11 sheets, 167 KB, 6,122 formulas, 2 tables. It stays outside the repository; the
digest output was kept under the ignored `build/` folder. The source file's hash was
unchanged after the run.

| Measure | Result |
| --- | --- |
| Digest time, PowerShell 7 | 45 s (with or without lint) |
| Digest size | 37,492 characters, nearly twice the 20,000-character excerpt limit |
| Findings | 45 |

What the trial showed:

- **Speed.** `ConvertTo-PilotR1C1` costs about 5.7 ms per call because its regex
  evaluators are PowerShell script blocks. It runs once per non-shared formula, which
  accounts for nearly all of the 45 seconds.
- **Truncation drops the findings first.** The Findings section comes last, so the
  excerpt limit cuts it before anything else.
- **About a third of the findings are real, and they are the valuable ones.** Eleven
  positional links are hand-wired with differing row offsets (one summary column points
  at the next sheet with offsets of +1, +6, 0 and +2), and fixed-height ranges are real.
- **Roughly twenty are false alarms from stacked regions.** Several sheets hold more than
  one block (a snapshot table, a settings area, then a 120-month schedule with its own
  header row). The lint treats each column as one region with one header, so the second
  block's header and labels read as typed values over formulas, text among numbers and
  mixed formula patterns. One column header was taken from a date serial.
- **What it missed.** The payoff logic is hard-wired to exactly three debts (a ranking
  over a three-row range and one column triple per debt in the schedule), and the
  schedule stops at 120 months. Adding a fourth card means rewiring, which is the most
  useful thing a reviewer could tell this owner.
- **Privacy boundary.** No amounts left the digest, but account and card names, and note
  text, appear in note rows and sample rows.

## Step one of the engine: fast and complete (2026-12-09)

- `ConvertTo-PilotR1C1` is one precompiled regex with named alternatives (string
  literal, cell, whole-column range, whole-row range), walked with a StringBuilder. No
  script blocks run per match. About 0.28 ms per formula, down from about 4 ms. On the
  edge cases tried, the output matches the old three-pass version, except one case the
  old version got wrong: a range starting at its own cell.
- `Read-PilotWorksheet` reads each cell's children and address inline instead of through
  helper functions.
- The Findings section comes right after the two heading lines. `Get-PilotWorkbookDigest
  -MaxCharacters` renders at detail level 0 to 5 until the text fits: 1 drops sample
  rows; 2 caps patterns at 15, validations at 5 and notes at 2 per sheet; 3 keeps 5
  patterns and no notes or validations; 4 keeps sheet facts, tables and header rows; 5
  keeps sheet facts only. A line under the heading names the level. If even level 5 is
  over budget, the excerpt cut drops sheet facts from the end, never findings.
- Sanitized fixture: `New-PilotTrialShapeWorkbook` in `tests/TestHelpers.ps1` builds 11
  sheets and about 5,600 per-cell formulas with the trial's shapes: stacked regions, a
  summary column hand-wired to the next sheet at offsets +1, +6, 0 and +2, a RANK over
  three rows with one column triple per debt over 120 months, a date-serial header and
  fixed-height SUMIFS ranges.

| Fixture measure | Before | After |
| --- | --- | --- |
| Digest time, PowerShell 7 | 21.4 s | 2.3 s |
| Digest time, Windows PowerShell 5.1 | not measured | 2.5 s |
| Digest size, unbudgeted | 11,646 characters | 11,651 (same content, Findings moved first) |
| Findings | 22 | 22, of which 8 are stacked-region false alarms |

The fixture's digest fits in 20,000 characters without trimming. The trimming tests use
an 8,000-character budget instead. The under-5-second target on the real trial
workbook has not been measured yet, because that file is not on this machine.

## Direction: the structure engine

Audience: the owner first, then everyday Excel users. The position is the job Claude for
Excel's own documentation does not recommend it for: reviewing workbook logic when the
figures must stay on the machine, with deterministic and reproducible checks, on files
at rest, without Microsoft 365. Claude for Excel already owns in-workbook conversation,
cell citations, editing and model building; this engine does not compete there.

Sequence, each step proven on the trial workbook and a sanitized synthetic fixture that
reproduces its shapes:

1. **Fast and complete.** Replace the script-block regex evaluators so the trial
   workbook digests in under 5 seconds; put Findings first and fit the digest to the
   excerpt budget by trimming sheet detail, never findings.
2. **Regions.** Split each sheet into blocks with their own header rows before linting,
   removing the stacked-region false alarms. Track the false-alarm count on the fixture.
3. **Input, calculation and output map.** From formula text alone: which regions are
   inputs, calculations and outputs, the sheet-to-sheet flow, circular references,
   unused inputs, and logic sized to a fixed number of items (the three-debt case).
4. **Logic compare.** Digest two versions and report only what changed in the logic:
   new or changed formula patterns, ranges that stopped growing, moved links, new errors.
   Value changes are ignored.
5. **Strict privacy mode.** Mask text in sample and note rows as well as numbers, show
   exactly what would be sent with a hash, and frame all workbook text as untrusted data.
6. **Engine outside the app.** A PowerShell module with Markdown and JSON output and exit
   codes, usable from PowerShell 7 on macOS and Linux, then a Claude Code skill over it.
7. The apply-and-iterate loop (step three above), built on the logic compare.
