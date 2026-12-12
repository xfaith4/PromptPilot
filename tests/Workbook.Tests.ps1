BeforeAll {
    $script:Root = Split-Path -Parent $PSScriptRoot
    . (Join-Path $script:Root 'PromptPilot.Core.ps1')
    . (Join-Path $PSScriptRoot 'TestHelpers.ps1')
}

Describe 'A1 to R1C1 formula normalisation' {
    It 'converts <Formula> at <Cell> to <Expected>' -ForEach @(
        @{ Formula = '$A$1'; Cell = 'B2'; Expected = 'R1C1' }
        @{ Formula = 'A1'; Cell = 'B2'; Expected = 'R[-1]C[-1]' }
        @{ Formula = 'A$1+$A1'; Cell = 'B2'; Expected = 'R1C[-1]+R[-1]C1' }
        @{ Formula = 'SUM(A1:A3)'; Cell = 'A4'; Expected = 'SUM(R[-3]C:R[-1]C)' }
        @{ Formula = 'SUM(A:A)'; Cell = 'C1'; Expected = 'SUM(C[-2]:C[-2])' }
        @{ Formula = 'COUNTA(1:1)'; Cell = 'B2'; Expected = 'COUNTA(R[-1]:R[-1])' }
        @{ Formula = 'LOG10(100)+ATAN2(1,2)'; Cell = 'A1'; Expected = 'LOG10(100)+ATAN2(1,2)' }
        @{ Formula = 'IF(A1="A1","Q1 Data",0)'; Cell = 'B1'; Expected = 'IF(RC[-1]="A1","Q1 Data",0)' }
        @{ Formula = "'Q1 Data'!A1+Sheet2!`$B`$2"; Cell = 'A2'; Expected = "'Q1 Data'!R[-1]C+Sheet2!R2C2" }
        @{ Formula = 'tblAccounts[Balance]*Rate2'; Cell = 'A1'; Expected = 'tblAccounts[Balance]*Rate2' }
        @{ Formula = 'IF(A1="say ""A1"" ok",B2,C3)'; Cell = 'B2'; Expected = 'IF(R[-1]C[-1]="say ""A1"" ok",RC,R[1]C[1])' }
        @{ Formula = 'SUM($A:$C)+COUNT($2:$9)'; Cell = 'D5'; Expected = 'SUM(C1:C3)+COUNT(R2:R9)' }
        # A range starting at its own cell: the earlier three-pass version re-read the converted "RC:R" as a column range.
        @{ Formula = 'SUM(A1:B2)'; Cell = 'A1'; Expected = 'SUM(RC:R[1]C[1])' }
        @{ Formula = '_xlfn.XLOOKUP(A2,Data!A:A,Data!B:B)'; Cell = 'C2'; Expected = '_xlfn.XLOOKUP(RC[-2],Data!C[-2]:C[-2],Data!C[-1]:C[-1])' }
    ) {
        $address = ConvertTo-PilotCellAddress $Cell
        ConvertTo-PilotR1C1 $Formula $address.Row $address.Column | Should -Be $Expected
    }
    It 'maps column names in both directions including the two-letter boundary' {
        Get-PilotColumnIndex 'A' | Should -Be 1
        Get-PilotColumnIndex 'Z' | Should -Be 26
        Get-PilotColumnIndex 'AA' | Should -Be 27
        Get-PilotColumnName 27 | Should -Be 'AA'
        Get-PilotColumnName 702 | Should -Be 'ZZ'
        (ConvertTo-PilotRangeInfo 'D2:D4').Count | Should -Be 3
        (ConvertTo-PilotRangeInfo 'B10:C11').Count | Should -Be 4
    }
}

Describe 'Workbook structural digest' {
    BeforeAll {
        $script:WorkbookPath = New-PilotTestWorkbook (Join-Path $TestDrive 'budget.xlsx')
        $script:Digest = Get-PilotWorkbookDigest -Path $script:WorkbookPath
        $script:Lines = $script:Digest.Text -split "`n"
    }
    It 'reports the sheet inventory, hidden state, tables and defined names' {
        $script:Digest.SheetCount | Should -Be 2
        $script:Digest.TableCount | Should -Be 1
        $script:Digest.FormulaCount | Should -Be 8
        $script:Lines[0] | Should -Match '^Workbook digest: budget\.xlsx \(\d+ KB; 2 sheets; 8 formulas; 1 tables; 1 defined names; numbers masked as #\)$'
        $script:Lines | Should -Contain '## Sheet "Accounts"'
        $script:Lines | Should -Contain '## Sheet "Hidden" [hidden]'
        $script:Lines | Should -Contain 'Table tblAccounts (A1:E4)'
        $script:Lines | Should -Contain '  Rate = Accounts!$D$1'
        $script:Digest.Text | Should -Not -Match '_xlnm'
    }
    It 'emits the header row, the author note and sheet facts' {
        $script:Lines | Should -Contain 'Header (row 1): Account | Type | Balance | Rate | Total'
        $script:Lines | Should -Contain '  row 6: "Enter balances as of the first day of each month"'
        @($script:Lines | Where-Object { $_ -like 'range A1:E6; 6 rows x 5 columns used; 5 formulas; 1 table; frozen at A2; 1 merged ranges' }).Count | Should -Be 1
    }
    It 'collapses shared and repeated formulas into R1C1 patterns with the range they fill' {
        $script:Lines | Should -Contain '  D2:D4 (3 cells): =RC[-1]*0.1'
        $script:Lines | Should -Contain '  E2:E3 (2 cells): =SUM(R2C3:R4C3)'
        $script:Lines | Should -Contain "  A1 (1 cell): =Accounts!R[1]C[2]+'Accounts'!R3C3+LOG10(100)"
        $script:Lines | Should -Contain '  A2 (1 cell): =SUM(Accounts!C[2]:C[2])'
        $script:Lines | Should -Contain '  B2 (1 cell): =COUNTA(Accounts!R:R[2])'
    }
    It 'lists validations and masks numbers in sample rows while keeping text' {
        $script:Lines | Should -Contain '  list B2:B4: "Bank,Card"'
        $script:Lines | Should -Contain '  row 2 from A: Checking | Bank | # | # | #'
        $script:Lines | Should -Contain '  row 3 from A: Visa | Card | # | # | #'
        $script:Lines | Should -Contain '  row 4 from A: Savings | Bank | Input needed | #'
        $script:Digest.Text | Should -Not -Match '1250'
        (Get-PilotWorkbookDigest -Path $script:WorkbookPath -MaskValues $false).Text | Should -Match '1250\.5'
    }
    It 'routes .xlsx through Read-PilotAttachment as a workbook digest with the standard excerpt shape' {
        $attachment = Read-PilotAttachment $script:WorkbookPath
        $attachment.Kind | Should -Be 'Workbook'
        $attachment.Name | Should -Be 'budget.xlsx'
        $attachment.Text | Should -Be $script:Digest.Text
        $attachment.OriginalCharacters | Should -Be $script:Digest.Text.Length
        $attachment.Truncated | Should -BeFalse
        $short = Read-PilotAttachment $script:WorkbookPath -MaxCharacters 40
        $short.IncludedCharacters | Should -Be 40
        $short.Truncated | Should -BeTrue
    }
    It 'rejects oversized, corrupt and non-workbook zip files with a clear message' {
        { Read-PilotAttachment $script:WorkbookPath -MaxWorkbookBytes 100 } | Should -Throw '*larger than 0 MB*'
        $corrupt = Join-Path $TestDrive 'corrupt.xlsx'
        [IO.File]::WriteAllText($corrupt, 'not a zip at all')
        { Read-PilotAttachment $corrupt } | Should -Throw '*could not be opened*'
        $plainZip = Join-Path $TestDrive 'plain.xlsx'
        $archive = [IO.Compression.ZipFile]::Open($plainZip, [IO.Compression.ZipArchiveMode]::Create)
        try { $writer = [IO.StreamWriter]::new($archive.CreateEntry('readme.txt').Open()); try { $writer.Write('hello') } finally { $writer.Dispose() } } finally { $archive.Dispose() }
        { Read-PilotAttachment $plainZip } | Should -Throw '*could not be opened*'
    }
    It 'appends deterministic findings for the fixture without leaking amounts' {
        $script:Digest.FindingCount | Should -Be 2
        $script:Lines | Should -Contain '  [fixed-rows] Accounts!E2:E3: fixed-height range (rows 2-4) in =SUM(R2C3:R4C3); it will not grow when rows are added below. A table column or whole-column reference does.'
        $script:Lines | Should -Contain '  [text-in-numbers] Accounts!C4: column "Balance" has 1 text value among 2 numbers, e.g. "Input needed" at C4; arithmetic over this column will skip or fail on them.'
        $script:Lines[1] | Should -Match 'Findings section'
        (Read-PilotAttachment $script:WorkbookPath).FindingCount | Should -Be 2
    }
}

Describe 'Workbook lint findings' {
    BeforeAll {
        $script:LintPath = New-PilotTestWorkbook (Join-Path $TestDrive 'lint.xlsx') -WithLintSheet
        $script:LintDigest = Get-PilotWorkbookDigest -Path $script:LintPath
        $script:LintLines = $script:LintDigest.Text -split "`n"
    }
    It 'reads the third sheet and keeps the inventory line consistent' {
        $script:LintDigest.SheetCount | Should -Be 3
        $script:LintDigest.FormulaCount | Should -Be 17
        $script:LintDigest.FindingCount | Should -Be 7
        $script:LintLines[0] | Should -Match '^Workbook digest: lint\.xlsx \(\d+ KB; 3 sheets; 17 formulas; 1 tables; 1 defined names; numbers masked as #\)$'
    }
    It 'flags fixed-height ranges and row-by-row links to another sheet' {
        $fixed = @($script:LintDigest.Findings | Where-Object Rule -eq 'fixed-rows')
        $fixed.Count | Should -Be 1
        $fixed[0].Sheet | Should -Be 'Accounts'
        $fixed[0].Range | Should -Be 'E2:E3'
        $positional = @($script:LintDigest.Findings | Where-Object Rule -eq 'positional-link')
        $positional.Count | Should -Be 1
        $positional[0].Text | Should -Be '[positional-link] Budget!E2:E4: links row-by-row to another sheet by position in =Accounts!R[3]C[-3]; a lookup by key (XLOOKUP, INDEX/MATCH or a table column) survives sorting and inserted rows.'
    }
    It 'flags mixed formula columns and typed-over cells but not a lone total row' {
        $mixed = @($script:LintDigest.Findings | Where-Object Rule -eq 'mixed-formulas')
        $mixed.Count | Should -Be 1
        $mixed[0].Range | Should -Be 'D2:D6'
        $mixed[0].Message | Should -Match '^column "Variance" mixes 2 formula patterns: =RC\[-1\]-RC\[-2\] in 2 cells from row 2; =\(RC\[-1\]-RC\[-2\]\)\*1 in 1 cell from row 3\.'
        $mixed[0].Message | Should -Not -Match 'SUM'
        $typed = @($script:LintDigest.Findings | Where-Object Rule -eq 'typed-over-formulas')
        $typed.Count | Should -Be 1
        $typed[0].Text | Should -Be '[typed-over-formulas] Budget!D4: column "Variance" has 1 typed value inside the formula range (row 4); a formula was probably overwritten.'
        # Accounts column D is one shared formula over D2:D4 and column B6:C6 holds only totals: neither is a finding.
        @($script:LintDigest.Findings | Where-Object { $_.Sheet -eq 'Accounts' -and $_.Rule -in @('mixed-formulas', 'typed-over-formulas') }).Count | Should -Be 0
    }
    It 'flags text among numbers and cached error values while masking figures' {
        $text = @($script:LintDigest.Findings | Where-Object Rule -eq 'text-in-numbers')
        @($text | ForEach-Object { $_.Sheet + '!' + $_.Range }) | Should -Be @('Accounts!C4', 'Budget!B3')
        $text[1].Message | Should -Match '"Planned" has 1 text value among 3 numbers, e\.g\. "TBD" at B3'
        $errors = @($script:LintDigest.Findings | Where-Object Rule -eq 'errors')
        $errors.Count | Should -Be 1
        $errors[0].Text | Should -Be '[errors] Budget!D6: column "Variance" holds 1 error value (#DIV/0!); a formula is broken or divides by an empty cell.'
        $script:LintDigest.Text | Should -Not -Match '1250|350|420|\b130\b'
    }
    It 'places the Findings section before the sheets and honours -Lint and -MaxFindings' {
        $header = [Array]::IndexOf($script:LintLines, '## Findings (7 from deterministic checks; prioritise and explain rather than re-derive)')
        $header | Should -BeGreaterThan 0
        $firstSheet = [Array]::FindIndex($script:LintLines, [Predicate[string]] { param($line) $line -like '## Sheet*' })
        $header | Should -BeLessThan $firstSheet
        [Array]::IndexOf($script:LintLines, 'Defined names:') | Should -BeGreaterThan $header
        $quiet = Get-PilotWorkbookDigest -Path $script:LintPath -Lint $false
        $quiet.FindingCount | Should -Be 0
        $quiet.Text | Should -Not -Match 'Findings'
        $capped = Get-PilotWorkbookDigest -Path $script:LintPath -MaxFindings 2
        ($capped.Text -split "`n") | Should -Contain '  ... 5 more findings'
        (Read-PilotAttachment $script:LintPath).FindingCount | Should -Be 7
    }
    It 'carries the shared formula pattern to child cells and marks error cells' {
        $archive = [IO.Compression.ZipFile]::OpenRead($script:LintPath)
        try {
            $strings = @(Get-PilotSharedStringTable $archive)
            $accounts = Read-PilotWorksheet $archive 'xl/worksheets/sheet1.xml' $strings 1000
            $accounts.Rows[2][4].Pattern | Should -Be '=RC[-1]*0.1'
            $accounts.Rows[3][4].Pattern | Should -Be '=RC[-1]*0.1'
            $accounts.Rows[4][4].Pattern | Should -Be '=RC[-1]*0.1'
            $accounts.Rows[2][3].Pattern | Should -Be ''
            $budget = Read-PilotWorksheet $archive 'xl/worksheets/sheet3.xml' $strings 1000
            $budget.Rows[6][4].Kind | Should -Be 'error'
            $budget.Rows[6][4].Value | Should -Be '#DIV/0!'
            $budget.Rows[6][4].Pattern | Should -Be '=SUM(R[-4]C:R[-1]C)/0'
        }
        finally { $archive.Dispose() }
    }
}

Describe 'Workbook digest on the trial-shaped fixture' {
    # Sanitized synthetic stand-in for the 2026-12-09 real-workbook trial (see New-PilotTrialShapeWorkbook).
    BeforeAll {
        $script:TrialPath = New-PilotTrialShapeWorkbook (Join-Path $TestDrive 'trial-shape.xlsx')
        $timer = [Diagnostics.Stopwatch]::StartNew()
        $script:TrialDigest = Get-PilotWorkbookDigest -Path $script:TrialPath
        $script:TrialSeconds = $timer.Elapsed.TotalSeconds
        $script:TrialLines = $script:TrialDigest.Text -split "`n"
    }
    It 'digests eleven sheets and about five thousand per-cell formulas within the time budget' {
        $script:TrialDigest.SheetCount | Should -Be 11
        $script:TrialDigest.FormulaCount | Should -BeGreaterThan 5000
        # 21 s before the R1C1 rewrite, about 2.5 s after on a developer machine; the ceiling leaves room for CI runners.
        $script:TrialSeconds | Should -BeLessThan 12
    }
    It 'keeps the R1C1 conversion free of script-block evaluators' {
        $source = (Get-Command ConvertTo-PilotR1C1).ScriptBlock.ToString()
        $source | Should -Not -Match 'MatchEvaluator'
        $source | Should -Not -Match '&\s*\$'
    }
    It 'reports the hand-wired offsets and the three-row logic as real findings' {
        $links = @($script:TrialDigest.Findings | Where-Object { $_.Rule -eq 'positional-link' -and $_.Sheet -eq 'Your Plan Forward' })
        @($links | ForEach-Object { $_.Range }) | Should -Be @('B4:B5', 'B6:B7', 'B8:B9', 'B10:B11')
        $links[1].Message | Should -Match "='Data Needed'!R\[6\]C;"
        $rank = @($script:TrialDigest.Findings | Where-Object { $_.Rule -eq 'fixed-rows' -and $_.Sheet -eq 'Debt Plan' })
        $rank.Count | Should -Be 1
        $rank[0].Message | Should -Match 'rows 2-4.*RANK'
        @($script:TrialDigest.Findings | Where-Object { $_.Rule -eq 'fixed-rows' -and $_.Sheet -eq 'Monthly Summary' }).Count | Should -Be 3
    }
    It 'tracks the stacked-region false alarms the regions step must remove' {
        # Baseline before region splitting: column-wise lint reads the second and third blocks of these two sheets as
        # one region. Roadmap "Regions" drives this count to zero; update it there, not here.
        $falseAlarms = @($script:TrialDigest.Findings | Where-Object { $_.Sheet -in @('Debt Plan', 'Balance Transfer') -and $_.Rule -in @('typed-over-formulas', 'text-in-numbers', 'mixed-formulas') })
        $falseAlarms.Count | Should -Be 8
    }
    It 'fits a tight budget by trimming sheet detail, never findings' {
        $full = $script:TrialDigest.Text.Length
        $budget = 8000
        $full | Should -BeGreaterThan $budget
        $fitted = Get-PilotWorkbookDigest -Path $script:TrialPath -MaxCharacters $budget
        $fitted.Text.Length | Should -BeLessOrEqual $budget
        $fitted.DetailLevel | Should -BeGreaterThan 0
        $fitted.FindingCount | Should -Be $script:TrialDigest.FindingCount
        $lines = $fitted.Text -split "`n"
        foreach ($finding in $fitted.Findings) { $lines | Should -Contain ('  ' + $finding.Text) }
        $lines[2] | Should -Match '^Detail trimmed to fit the 8,000-character budget: .+\. Findings are complete\.$'
        @($lines | Where-Object { $_ -like '## Sheet*' }).Count | Should -Be 11
        $script:TrialDigest.DetailLevel | Should -Be 0
        $script:TrialLines | Should -Not -Contain 'Detail trimmed'
    }
    It 'passes the excerpt limit through Read-PilotAttachment and keeps findings when the floor is over budget' {
        $attachment = Read-PilotAttachment $script:TrialPath -MaxCharacters 8000
        $attachment.Truncated | Should -BeFalse
        $attachment.IncludedCharacters | Should -BeLessOrEqual 8000
        $attachment.DetailLevel | Should -BeGreaterThan 0
        # Below the smallest level (findings plus one fact line per sheet) the hard cut drops sheet facts from the end.
        $tight = Read-PilotAttachment $script:TrialPath -MaxCharacters 6000
        $tight.Truncated | Should -BeTrue
        $tight.DetailLevel | Should -Be 5
        foreach ($finding in $script:TrialDigest.Findings) { $tight.Text | Should -BeLike ('*' + [Management.Automation.WildcardPattern]::Escape($finding.Text) + '*') }
    }
}
