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
