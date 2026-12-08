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
}
