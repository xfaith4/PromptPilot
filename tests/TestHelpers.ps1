function Start-PilotMockServer {
    param([object[]]$Responses = @(), [string]$Body = '', [int]$Status = 200)
    if (-not $Responses.Count) { $Responses = @(@{ Body = $Body; Status = $Status; DelayMs = 0 }) }
    $listener = $null
    for ($attempt = 0; $attempt -lt 12; $attempt++) {
        $port = Get-Random -Minimum 20000 -Maximum 59000
        $candidate = [Net.HttpListener]::new()
        $candidate.Prefixes.Add("http://127.0.0.1:$port/")
        try { $candidate.Start(); $listener = $candidate; break } catch { $candidate.Close() }
    }
    if (-not $listener) { throw 'Could not start the loopback mock server.' }
    $requests = [Collections.Concurrent.ConcurrentQueue[object]]::new()
    $worker = [Management.Automation.PowerShell]::Create()
    $null = $worker.AddScript({
        param($Listener, $Responses, $Requests)
        $index = 0
        while ($Listener.IsListening) {
            try {
                $context = $Listener.GetContext()
                $reader = [IO.StreamReader]::new($context.Request.InputStream, [Text.Encoding]::UTF8)
                try { $body = $reader.ReadToEnd() } finally { $reader.Dispose() }
                $Requests.Enqueue(@{ Method = $context.Request.HttpMethod; Path = $context.Request.Url.PathAndQuery; Body = $body })
                $reply = $Responses[[Math]::Min($index, $Responses.Count - 1)]
                $index++
                if ($reply.DelayMs) { Start-Sleep -Milliseconds $reply.DelayMs }
                $bytes = [Text.Encoding]::UTF8.GetBytes([string]$reply.Body)
                $context.Response.StatusCode = [int]$reply.Status
                $context.Response.ContentType = 'application/json'
                $context.Response.Headers['request-id'] = 'req_mock'
                if ($reply.RetryAfter) { $context.Response.Headers['Retry-After'] = [string]$reply.RetryAfter }
                $context.Response.ContentLength64 = $bytes.Length
                $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
                $context.Response.Close()
            }
            catch { if (-not $Listener.IsListening) { break } }
        }
    }).AddArgument($listener).AddArgument($Responses).AddArgument($requests)
    $handle = $worker.BeginInvoke()
    return @{ Listener = $listener; Worker = $worker; Handle = $handle; Requests = $requests; Base = "http://127.0.0.1:$port" }
}

function Stop-PilotMockServer {
    param($Server)
    if ($Server) {
        try { $Server.Listener.Stop(); $Server.Listener.Close() } catch { }
        try { $Server.Worker.Stop(); $Server.Worker.Dispose() } catch { }
    }
}

function New-PilotMockProvider {
    param($Server, [string]$Name = 'Anthropic')
    $provider = (Get-PilotProviders)[$Name].Clone()
    $provider.ApiBase = $Server.Base
    $provider.ModelsUri = $Server.Base + '/models'
    return $provider
}

function New-PilotMockBudget {
    param([double]$Limit = 1)
    return New-PilotBudget -LimitUsd $Limit -Pricing @{ Known = $true; InputPerMillion = 1.0; OutputPerMillion = 2.0 }
}

function New-PilotMockOptions {
    return @{ Prompt = 'Fix the CSV parser. Preserve blank rows. Do not add dependencies.'; Context = ''; Goals = 'Keep every constraint.'; Model = 'claude-opus-5-5'; Iterations = 2; MaxOutputTokens = 512; BudgetUsd = 1; Profile = 'Coding task'; IncludeFile = $false; FilePath = ''; Pricing = @{ Known = $true; InputPerMillion = 1.0; OutputPerMillion = 2.0 } }
}

function New-PilotTestWorkbook {
    <#
    .SYNOPSIS
        Writes a small synthetic .xlsx (raw OOXML, no Excel or module needed) covering the structures the digest reports.
    #>
    param([Parameter(Mandatory)][string]$Path, [switch]$WithLintSheet)
    $main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'
    $rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
    $pkg = 'http://schemas.openxmlformats.org/package/2006/relationships'
    $parts = [ordered]@{
        '[Content_Types].xml' = '<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/worksheets/sheet2.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/><Override PartName="/xl/tables/table1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.table+xml"/></Types>'
        '_rels/.rels' = "<Relationships xmlns=`"$pkg`"><Relationship Id=`"rId1`" Type=`"$rel/officeDocument`" Target=`"xl/workbook.xml`"/></Relationships>"
        'xl/workbook.xml' = "<workbook xmlns=`"$main`" xmlns:r=`"$rel`"><sheets><sheet name=`"Accounts`" sheetId=`"1`" r:id=`"rId1`"/><sheet name=`"Hidden`" sheetId=`"2`" state=`"hidden`" r:id=`"rId2`"/></sheets><definedNames><definedName name=`"Rate`">Accounts!`$D`$1</definedName><definedName name=`"_xlnm.Print_Area`" localSheetId=`"0`">Accounts!`$A`$1:`$E`$6</definedName></definedNames></workbook>"
        'xl/_rels/workbook.xml.rels' = "<Relationships xmlns=`"$pkg`"><Relationship Id=`"rId1`" Type=`"$rel/worksheet`" Target=`"worksheets/sheet1.xml`"/><Relationship Id=`"rId2`" Type=`"$rel/worksheet`" Target=`"worksheets/sheet2.xml`"/><Relationship Id=`"rId3`" Type=`"$rel/sharedStrings`" Target=`"sharedStrings.xml`"/></Relationships>"
        'xl/sharedStrings.xml' = "<sst xmlns=`"$main`" count=`"12`" uniqueCount=`"12`"><si><t>Account</t></si><si><t>Type</t></si><si><t>Balance</t></si><si><t>Rate</t></si><si><t>Total</t></si><si><t>Checking</t></si><si><t>Bank</t></si><si><r><t>Vi</t></r><r><t>sa</t></r></si><si><t>Card</t></si><si><t>Savings</t></si><si><t>Enter balances as of the first day of each month</t></si><si><t>Input needed</t></si></sst>"
        'xl/worksheets/sheet1.xml' = "<worksheet xmlns=`"$main`" xmlns:r=`"$rel`"><dimension ref=`"A1:E6`"/><sheetViews><sheetView workbookViewId=`"0`"><pane ySplit=`"1`" topLeftCell=`"A2`" state=`"frozen`"/></sheetView></sheetViews><sheetData><row r=`"1`"><c r=`"A1`" t=`"s`"><v>0</v></c><c r=`"B1`" t=`"s`"><v>1</v></c><c r=`"C1`" t=`"s`"><v>2</v></c><c r=`"D1`" t=`"s`"><v>3</v></c><c r=`"E1`" t=`"s`"><v>4</v></c></row><row r=`"2`"><c r=`"A2`" t=`"s`"><v>5</v></c><c r=`"B2`" t=`"s`"><v>6</v></c><c r=`"C2`"><v>1250.5</v></c><c r=`"D2`"><f t=`"shared`" ref=`"D2:D4`" si=`"0`">C2*0.1</f><v>125.05</v></c><c r=`"E2`"><f>SUM(`$C`$2:`$C`$4)</f><v>3000</v></c></row><row r=`"3`"><c r=`"A3`" t=`"s`"><v>7</v></c><c r=`"B3`" t=`"s`"><v>8</v></c><c r=`"C3`"><v>-450</v></c><c r=`"D3`"><f t=`"shared`" si=`"0`"/><v>-45</v></c><c r=`"E3`"><f>SUM(`$C`$2:`$C`$4)</f><v>3000</v></c></row><row r=`"4`"><c r=`"A4`" t=`"s`"><v>9</v></c><c r=`"B4`" t=`"s`"><v>6</v></c><c r=`"C4`" t=`"s`"><v>11</v></c><c r=`"D4`"><f t=`"shared`" si=`"0`"/><v>0</v></c></row><row r=`"6`"><c r=`"A6`" t=`"s`"><v>10</v></c></row></sheetData><mergeCells count=`"1`"><mergeCell ref=`"A6:E6`"/></mergeCells><dataValidations count=`"1`"><dataValidation type=`"list`" allowBlank=`"1`" sqref=`"B2:B4`"><formula1>`"Bank,Card`"</formula1></dataValidation></dataValidations><tableParts count=`"1`"><tablePart r:id=`"rId1`"/></tableParts></worksheet>"
        'xl/worksheets/_rels/sheet1.xml.rels' = "<Relationships xmlns=`"$pkg`"><Relationship Id=`"rId1`" Type=`"$rel/table`" Target=`"../tables/table1.xml`"/></Relationships>"
        'xl/tables/table1.xml' = "<table xmlns=`"$main`" id=`"1`" name=`"tblAccounts`" displayName=`"tblAccounts`" ref=`"A1:E4`"><autoFilter ref=`"A1:E4`"/><tableColumns count=`"5`"><tableColumn id=`"1`" name=`"Account`"/><tableColumn id=`"2`" name=`"Type`"/><tableColumn id=`"3`" name=`"Balance`"/><tableColumn id=`"4`" name=`"Rate`"/><tableColumn id=`"5`" name=`"Total`"/></tableColumns></table>"
        'xl/worksheets/sheet2.xml' = "<worksheet xmlns=`"$main`"><sheetData><row r=`"1`"><c r=`"A1`" t=`"str`"><f>Accounts!C2+'Accounts'!`$C`$3+LOG10(100)</f><v>802.5</v></c></row><row r=`"2`"><c r=`"A2`"><f>SUM(Accounts!C:C)</f><v>800</v></c><c r=`"B2`"><f>COUNTA(Accounts!2:4)</f><v>12</v></c></row></sheetData></worksheet>"
    }
    if ($WithLintSheet) {
        # Third sheet "Budget" carries one of each lint smell: a positional link to Accounts (E2:E4), a column mixing two
        # formula patterns with a typed value in the middle (D), text among numbers (B3) and a cached #DIV/0! (D6).
        $parts['[Content_Types].xml'] = $parts['[Content_Types].xml'].Replace('</Types>', '<Override PartName="/xl/worksheets/sheet3.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>')
        $parts['xl/workbook.xml'] = $parts['xl/workbook.xml'].Replace('</sheets>', '<sheet name="Budget" sheetId="3" r:id="rId4"/></sheets>')
        $parts['xl/_rels/workbook.xml.rels'] = $parts['xl/_rels/workbook.xml.rels'].Replace('</Relationships>', "<Relationship Id=`"rId4`" Type=`"$rel/worksheet`" Target=`"worksheets/sheet3.xml`"/></Relationships>")
        $parts['xl/sharedStrings.xml'] = $parts['xl/sharedStrings.xml'].Replace('</sst>', '<si><t>Month</t></si><si><t>Planned</t></si><si><t>Actual</t></si><si><t>Variance</t></si><si><t>Jan</t></si><si><t>Feb</t></si><si><t>Mar</t></si><si><t>Apr</t></si><si><t>Source</t></si><si><t>TBD</t></si><si><t>Total</t></si></sst>')
        $parts['xl/worksheets/sheet3.xml'] = "<worksheet xmlns=`"$main`"><dimension ref=`"A1:E6`"/><sheetData>" +
            '<row r="1"><c r="A1" t="s"><v>12</v></c><c r="B1" t="s"><v>13</v></c><c r="C1" t="s"><v>14</v></c><c r="D1" t="s"><v>15</v></c><c r="E1" t="s"><v>20</v></c></row>' +
            '<row r="2"><c r="A2" t="s"><v>16</v></c><c r="B2"><v>100</v></c><c r="C2"><v>90</v></c><c r="D2"><f>C2-B2</f><v>-10</v></c><c r="E2" t="str"><f>Accounts!B5</f><v></v></c></row>' +
            '<row r="3"><c r="A3" t="s"><v>17</v></c><c r="B3" t="s"><v>21</v></c><c r="C3"><v>95</v></c><c r="D3"><f>(C3-B3)*1</f><v>0</v></c><c r="E3" t="str"><f>Accounts!B6</f><v></v></c></row>' +
            '<row r="4"><c r="A4" t="s"><v>18</v></c><c r="B4"><v>120</v></c><c r="C4"><v>110</v></c><c r="D4"><v>15</v></c><c r="E4" t="str"><f>Accounts!B7</f><v></v></c></row>' +
            '<row r="5"><c r="A5" t="s"><v>19</v></c><c r="B5"><v>130</v></c><c r="C5"><v>125</v></c><c r="D5"><f>C5-B5</f><v>-5</v></c></row>' +
            '<row r="6"><c r="A6" t="s"><v>22</v></c><c r="B6"><f>SUM(B2:B5)</f><v>350</v></c><c r="C6"><f>SUM(C2:C5)</f><v>420</v></c><c r="D6" t="e"><f>SUM(D2:D5)/0</f><v>#DIV/0!</v></c></row>' +
            '</sheetData></worksheet>'
    }
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    $archive = [IO.Compression.ZipFile]::Open($Path, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in $parts.Keys) {
            $entry = $archive.CreateEntry($name)
            $writer = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
            try { $writer.Write([string]$parts[$name]) } finally { $writer.Dispose() }
        }
    }
    finally { $archive.Dispose() }
    return $Path
}

function Write-PilotTestXlsx {
    <#
    .SYNOPSIS
        Writes a minimal .xlsx from sheet specs (raw OOXML, shared strings, optional table), the way Excel lays it out.
    .DESCRIPTION
        Each sheet spec is a hashtable with Name and Rows, where Rows maps row number to a map of column number to a cell
        spec @{ Value = ...; Formula = '...' }. Text values become shared strings; formulas with text results are t="str".
    #>
    param([Parameter(Mandatory)][string]$Path, [Parameter(Mandatory)][object[]]$Sheets)
    $main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'
    $rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships'
    $pkg = 'http://schemas.openxmlformats.org/package/2006/relationships'
    $strings = [Collections.Generic.List[string]]::new()
    $stringIndex = @{}
    $parts = [ordered]@{}
    $types = [Text.StringBuilder]::new('<?xml version="1.0" encoding="UTF-8"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/sharedStrings.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sharedStrings+xml"/>')
    $sheetList = [Text.StringBuilder]::new()
    $workbookRels = [Text.StringBuilder]::new()
    $tableNumber = 0
    for ($index = 0; $index -lt $Sheets.Count; $index++) {
        $sheet = $Sheets[$index]
        $number = $index + 1
        $null = $types.Append('<Override PartName="/xl/worksheets/sheet' + $number + '.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>')
        $null = $sheetList.Append('<sheet name="' + [Security.SecurityElement]::Escape($sheet.Name) + '" sheetId="' + $number + '" r:id="rId' + $number + '"/>')
        $null = $workbookRels.Append('<Relationship Id="rId' + $number + '" Type="' + $rel + '/worksheet" Target="worksheets/sheet' + $number + '.xml"/>')
        $xml = [Text.StringBuilder]::new('<worksheet xmlns="' + $main + '" xmlns:r="' + $rel + '"><sheetData>')
        foreach ($rowNumber in @($sheet.Rows.Keys | Sort-Object)) {
            $null = $xml.Append('<row r="' + $rowNumber + '">')
            $cells = $sheet.Rows[$rowNumber]
            foreach ($column in @($cells.Keys | Sort-Object)) {
                $cell = $cells[$column]
                $name = ''
                $c = [int]$column
                while ($c -gt 0) { $c--; $name = [string][char](65 + ($c % 26)) + $name; $c = [int][Math]::Floor($c / 26) }
                $ref = $name + $rowNumber
                $value = $cell.Value
                $isText = $value -is [string]
                if ($cell.ContainsKey('Formula') -and $cell.Formula) {
                    $typeAttribute = $(if ($isText) { ' t="str"' } else { '' })
                    $null = $xml.Append('<c r="' + $ref + '"' + $typeAttribute + '><f>' + [Security.SecurityElement]::Escape($cell.Formula) + '</f><v>' + [Security.SecurityElement]::Escape([string]$value) + '</v></c>')
                }
                elseif ($isText) {
                    if (-not $stringIndex.ContainsKey($value)) { $stringIndex[$value] = $strings.Count; $strings.Add($value) }
                    $null = $xml.Append('<c r="' + $ref + '" t="s"><v>' + $stringIndex[$value] + '</v></c>')
                }
                else { $null = $xml.Append('<c r="' + $ref + '"><v>' + ([double]$value).ToString([Globalization.CultureInfo]::InvariantCulture) + '</v></c>') }
            }
            $null = $xml.Append('</row>')
        }
        $null = $xml.Append('</sheetData>')
        if ($sheet.ContainsKey('Validations')) {
            $null = $xml.Append('<dataValidations count="' + $sheet.Validations.Count + '">')
            foreach ($validation in $sheet.Validations) { $null = $xml.Append('<dataValidation type="list" allowBlank="1" sqref="' + $validation.Range + '"><formula1>' + [Security.SecurityElement]::Escape($validation.Formula) + '</formula1></dataValidation>') }
            $null = $xml.Append('</dataValidations>')
        }
        if ($sheet.ContainsKey('Table')) {
            $tableNumber++
            $null = $xml.Append('<tableParts count="1"><tablePart r:id="rId1"/></tableParts>')
            $null = $types.Append('<Override PartName="/xl/tables/table' + $tableNumber + '.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.table+xml"/>')
            $parts['xl/worksheets/_rels/sheet' + $number + '.xml.rels'] = '<Relationships xmlns="' + $pkg + '"><Relationship Id="rId1" Type="' + $rel + '/table" Target="../tables/table' + $tableNumber + '.xml"/></Relationships>'
            $columns = @(foreach ($columnName in $sheet.Table.Columns) { '<tableColumn id="' + ([array]::IndexOf($sheet.Table.Columns, $columnName) + 1) + '" name="' + $columnName + '"/>' })
            $parts['xl/tables/table' + $tableNumber + '.xml'] = '<table xmlns="' + $main + '" id="' + $tableNumber + '" name="' + $sheet.Table.Name + '" displayName="' + $sheet.Table.Name + '" ref="' + $sheet.Table.Range + '"><autoFilter ref="' + $sheet.Table.Range + '"/><tableColumns count="' + $columns.Count + '">' + ($columns -join '') + '</tableColumns></table>'
        }
        $null = $xml.Append('</worksheet>')
        $parts['xl/worksheets/sheet' + $number + '.xml'] = $xml.ToString()
    }
    $null = $workbookRels.Append('<Relationship Id="rId' + ($Sheets.Count + 1) + '" Type="' + $rel + '/sharedStrings" Target="sharedStrings.xml"/>')
    $null = $types.Append('</Types>')
    $parts['[Content_Types].xml'] = $types.ToString()
    $parts['_rels/.rels'] = '<Relationships xmlns="' + $pkg + '"><Relationship Id="rId1" Type="' + $rel + '/officeDocument" Target="xl/workbook.xml"/></Relationships>'
    $parts['xl/workbook.xml'] = '<workbook xmlns="' + $main + '" xmlns:r="' + $rel + '"><sheets>' + $sheetList.ToString() + '</sheets></workbook>'
    $parts['xl/_rels/workbook.xml.rels'] = '<Relationships xmlns="' + $pkg + '">' + $workbookRels.ToString() + '</Relationships>'
    $parts['xl/sharedStrings.xml'] = '<sst xmlns="' + $main + '" count="' + $strings.Count + '" uniqueCount="' + $strings.Count + '">' + (($strings | ForEach-Object { '<si><t>' + [Security.SecurityElement]::Escape($_) + '</t></si>' }) -join '') + '</sst>'
    if (Test-Path -LiteralPath $Path) { Remove-Item -LiteralPath $Path -Force }
    $archive = [IO.Compression.ZipFile]::Open($Path, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($name in $parts.Keys) {
            $entry = $archive.CreateEntry($name)
            $writer = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
            try { $writer.Write([string]$parts[$name]) } finally { $writer.Dispose() }
        }
    }
    finally { $archive.Dispose() }
    return $Path
}

function New-PilotTrialShapeWorkbook {
    <#
    .SYNOPSIS
        Writes a sanitized synthetic household-budget workbook that reproduces the shapes of the 2026-12-09 real-workbook trial.
    .DESCRIPTION
        Eleven sheets and about five thousand formulas, almost all written per cell (not shared) so the R1C1 conversion
        runs once per formula as it did on the trial file. Shapes reproduced, with invented names and figures:
          - Stacked regions: "Debt Plan" and "Balance Transfer" hold a snapshot table, a settings area and a schedule with
            its own header row, so column-wise lint reads the second block's header and labels as findings.
          - Hand-wired positional links: "Your Plan Forward" column B points at "Data Needed" with row offsets +1, +6, 0, +2.
          - Logic sized to three items: a RANK over a three-row range and one column triple per debt in a 120-month schedule.
          - A header cell that is a date serial ("Debt Plan" F1).
          - Fixed-height SUMIFS ranges over "Transactions" and a text value among numbers on "Data Needed".
    #>
    param([Parameter(Mandatory)][string]$Path)
    $sheets = [Collections.Generic.List[object]]::new()
    $new = { param([string]$Name) $s = @{ Name = $Name; Rows = @{} }; $sheets.Add($s); return $s }
    $set = {
        param($Sheet, [int]$Row, [int]$Column, $Value, [string]$Formula)
        if (-not $Sheet.Rows.ContainsKey($Row)) { $Sheet.Rows[$Row] = @{} }
        $Sheet.Rows[$Row][$Column] = @{ Value = $Value; Formula = $Formula }
    }
    $months = @('Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec')

    # 1. Overview with hand-wired links to the next sheet at offsets +1, +6, 0 and +2 (pairs, so each is a fill of 2 cells).
    $s = & $new 'Your Plan Forward'
    & $set $s 1 1 'This page pulls the headline numbers from the sheets that follow; update those, not this one.'
    & $set $s 3 1 'Measure'; & $set $s 3 2 'Value'; & $set $s 3 3 'Source'
    $targets = @(5, 6, 12, 13, 8, 9, 12, 13)
    for ($i = 0; $i -lt 8; $i++) { $row = 4 + $i; & $set $s $row 1 ('Measure ' + ($i + 1)); & $set $s $row 2 100 ("'Data Needed'!B" + $targets[$i]); & $set $s $row 3 'Data Needed' }

    # 2. Inputs: label/value pairs, one text value among numbers, a list validation.
    $s = & $new 'Data Needed'
    & $set $s 1 1 'Item'; & $set $s 1 2 'Value'; & $set $s 1 3 'Notes'
    for ($row = 2; $row -le 20; $row++) { & $set $s $row 1 ('Input ' + ($row - 1)); & $set $s $row 2 (($row * 37) % 900 + 50); & $set $s $row 3 $(if ($row % 2) { 'Monthly' } else { 'Yearly' }) }
    & $set $s 11 2 'TBD'
    $s.Validations = @(@{ Range = 'C2:C20'; Formula = '"Monthly,Yearly"' })

    # 3. Monthly summary: fixed-height SUMIFS over Transactions and a positional link per month to Debt Plan.
    $s = & $new 'Monthly Summary'
    foreach ($pair in @(@(1, 'Month'), @(2, 'Income'), @(3, 'Bills'), @(4, 'Spending'), @(5, 'Debt'), @(6, 'Net'))) { & $set $s 1 $pair[0] $pair[1] }
    for ($row = 2; $row -le 13; $row++) {
        & $set $s $row 1 $months[$row - 2]
        & $set $s $row 2 1000 ('SUMIFS(Transactions!$D$2:$D$801,Transactions!$E$2:$E$801,A' + $row + ',Transactions!$F$2:$F$801,"Income")')
        & $set $s $row 3 400 ('SUMIFS(Transactions!$D$2:$D$801,Transactions!$E$2:$E$801,A' + $row + ',Transactions!$F$2:$F$801,"Bill")')
        & $set $s $row 4 300 ('SUMIFS(Transactions!$D$2:$D$801,Transactions!$E$2:$E$801,A' + $row + ',Transactions!$F$2:$F$801,"Spending")')
        & $set $s $row 5 200 ("'Debt Plan'!L" + ($row + 13))
        & $set $s $row 6 100 ('B' + $row + '-C' + $row + '-D' + $row + '-E' + $row)
    }
    & $set $s 14 1 'Total'
    for ($column = 2; $column -le 6; $column++) { $letter = [string][char](64 + $column); & $set $s 14 $column 0 ('SUM(' + $letter + '2:' + $letter + '13)') }

    # 4. Bill calendar: a title row above the header, fixed lookups into Accounts, a running total.
    $s = & $new 'Bill Calendar'
    & $set $s 1 1 'Bills by day of the month, from the Accounts sheet.'
    & $set $s 2 1 'Day'; & $set $s 2 2 'Due'; & $set $s 2 3 'Flag'; & $set $s 2 4 'Running'; & $set $s 2 5 'Shown'
    for ($row = 3; $row -le 33; $row++) {
        & $set $s $row 1 ($row - 2)
        & $set $s $row 2 0 ('SUMIFS(Accounts!$C$2:$C$12,Accounts!$D$2:$D$12,A' + $row + ')')
        & $set $s $row 3 '' ('IF(B' + $row + '>0,"Due","")')
        & $set $s $row 4 0 $(if ($row -eq 3) { 'B3' } else { 'D' + ($row - 1) + '+B' + $row })
        & $set $s $row 5 '' ('C' + $row)
    }

    # 5. Budget: typed plan, SUMIFS actuals, variance, share of a fixed total row.
    $s = & $new 'Budget'
    foreach ($pair in @(@(1, 'Category'), @(2, 'Planned'), @(3, 'Actual'), @(4, 'Variance'), @(5, 'Share'))) { & $set $s 1 $pair[0] $pair[1] }
    for ($row = 2; $row -le 31; $row++) {
        & $set $s $row 1 ('Category ' + ($row - 1)); & $set $s $row 2 (($row * 53) % 600 + 20)
        & $set $s $row 3 0 ('SUMIFS(Transactions!$D$2:$D$801,Transactions!$C$2:$C$801,A' + $row + ')')
        & $set $s $row 4 0 ('C' + $row + '-B' + $row)
        & $set $s $row 5 0 ('IF($B$32=0,0,B' + $row + '/$B$32)')
    }
    & $set $s 32 1 'Total'
    for ($column = 2; $column -le 4; $column++) { $letter = [string][char](64 + $column); & $set $s 32 $column 0 ('SUM(' + $letter + '2:' + $letter + '31)') }

    # 6. Debt plan: snapshot table, settings area and a 120-month schedule stacked in one sheet, three debts hard-wired.
    $s = & $new 'Debt Plan'
    foreach ($pair in @(@(1, 'Debt'), @(2, 'Balance'), @(3, 'Rate'), @(4, 'Minimum'), @(5, 'Priority'))) { & $set $s 1 $pair[0] $pair[1] }
    & $set $s 1 6 46023
    $debts = @('Card A', 'Card B', 'Loan C')
    for ($i = 0; $i -lt 3; $i++) {
        $row = 2 + $i
        & $set $s $row 1 $debts[$i]; & $set $s $row 2 (1500 + 900 * $i); & $set $s $row 3 (0.19 + 0.02 * $i); & $set $s $row 4 (40 + 15 * $i)
        & $set $s $row 5 ($i + 1) ('RANK(C' + $row + ',$C$2:$C$4)')
    }
    & $set $s 5 1 'Total'; & $set $s 5 2 0 'SUM(B2:B4)'
    & $set $s 7 1 'Settings below drive the payoff schedule; change the extra payment to test scenarios.'
    & $set $s 8 1 'Extra payment'; & $set $s 8 2 150
    & $set $s 9 1 'Start date'; & $set $s 9 2 46023
    & $set $s 10 1 'Strategy'; & $set $s 10 2 'Avalanche'
    & $set $s 12 1 'Payoff schedule: 120 months from the start date, three debts side by side.'
    $scheduleHeaders = @('Month', 'Date', 'A Balance', 'A Payment', 'A Interest', 'B Balance', 'B Payment', 'B Interest', 'C Balance', 'C Payment', 'C Interest', 'Total Paid')
    for ($column = 1; $column -le 12; $column++) { & $set $s 14 $column $scheduleHeaders[$column - 1] }
    for ($row = 15; $row -le 134; $row++) {
        $previous = $row - 1
        if ($row -eq 15) { & $set $s $row 1 1 } else { & $set $s $row 1 ($row - 14) ('A' + $previous + '+1') }
        & $set $s $row 2 46023 ('EDATE($B$9,A' + $row + '-1)')
        for ($d = 0; $d -lt 3; $d++) {
            $balance = [string][char](67 + 3 * $d); $payment = [string][char](68 + 3 * $d); $interest = [string][char](69 + 3 * $d)
            $snapshot = 2 + $d
            if ($row -eq 15) { & $set $s $row (3 + 3 * $d) 1000 ('$B$' + $snapshot) }
            else { & $set $s $row (3 + 3 * $d) 1000 ('MAX(0,' + $balance + $previous + '+' + $interest + $previous + '-' + $payment + $previous + ')') }
            & $set $s $row (4 + 3 * $d) 50 ('IF(' + $balance + $row + '<=0,0,IF($E$' + $snapshot + '=1,$D$' + $snapshot + '+$B$8,$D$' + $snapshot + '))')
            & $set $s $row (5 + 3 * $d) 10 ($balance + $row + '*$C$' + $snapshot + '/12')
        }
        & $set $s $row 12 150 ('D' + $row + '+G' + $row + '+J' + $row)
    }

    # 7. Balance transfer: offer block, then a 24-month promo schedule with its own header.
    $s = & $new 'Balance Transfer'
    & $set $s 1 1 'Offer'; & $set $s 1 2 'Amount'; & $set $s 1 3 'Fee'; & $set $s 1 4 'Promo months'
    & $set $s 2 1 'Offer X'; & $set $s 2 2 2400; & $set $s 2 3 0.03; & $set $s 2 4 24
    & $set $s 3 1 'Fee charged'; & $set $s 3 2 0 'B2*C2'
    & $set $s 5 1 'Month'; & $set $s 5 2 'Balance'; & $set $s 5 3 'Payment'; & $set $s 5 4 'Remaining'
    for ($row = 6; $row -le 29; $row++) {
        & $set $s $row 1 ($row - 5)
        & $set $s $row 2 1000 $(if ($row -eq 6) { 'B2+B3' } else { 'D' + ($row - 1) })
        & $set $s $row 3 100 ('$B$2/$D$2')
        & $set $s $row 4 900 ('MAX(0,B' + $row + '-C' + $row + ')')
    }

    # 8. Business income: monthly table with a running total and a totals row.
    $s = & $new 'Business Income'
    foreach ($pair in @(@(1, 'Month'), @(2, 'Gross'), @(3, 'Set aside'), @(4, 'Net'), @(5, 'Year to date'))) { & $set $s 1 $pair[0] $pair[1] }
    for ($row = 2; $row -le 13; $row++) {
        & $set $s $row 1 $months[$row - 2]; & $set $s $row 2 (($row * 211) % 3000 + 500)
        & $set $s $row 3 0 ('B' + $row + '*0.3'); & $set $s $row 4 0 ('B' + $row + '-C' + $row)
        & $set $s $row 5 0 $(if ($row -eq 2) { 'D2' } else { 'E' + ($row - 1) + '+D' + $row })
    }
    & $set $s 14 1 'Total'; & $set $s 14 2 0 'SUM(B2:B13)'; & $set $s 14 4 0 'SUM(D2:D13)'

    # 9. Accounts as an Excel table.
    $s = & $new 'Accounts'
    foreach ($pair in @(@(1, 'Account'), @(2, 'Type'), @(3, 'Amount'), @(4, 'Due Day'), @(5, 'Autopay'), @(6, 'Yearly'))) { & $set $s 1 $pair[0] $pair[1] }
    for ($row = 2; $row -le 12; $row++) {
        & $set $s $row 1 ('Account ' + ($row - 1)); & $set $s $row 2 $(if ($row % 3) { 'Bill' } else { 'Card' })
        & $set $s $row 3 (($row * 29) % 250 + 15); & $set $s $row 4 (($row * 7) % 28 + 1); & $set $s $row 5 $(if ($row % 2) { 'Yes' } else { 'No' })
        & $set $s $row 6 0 ('C' + $row + '*12')
    }
    $s.Table = @{ Name = 'tblAccounts'; Range = 'A1:E12'; Columns = @('Account', 'Type', 'Amount', 'Due Day', 'Autopay') }

    # 10. Transactions: 800 typed rows with two per-row formulas.
    $s = & $new 'Transactions'
    foreach ($pair in @(@(1, 'Date'), @(2, 'Description'), @(3, 'Category'), @(4, 'Amount'), @(5, 'Month'), @(6, 'Kind'))) { & $set $s 1 $pair[0] $pair[1] }
    for ($row = 2; $row -le 801; $row++) {
        & $set $s $row 1 (46023 + [int][Math]::Floor(($row - 2) / 2.2)); & $set $s $row 2 ('Item ' + ($row - 1)); & $set $s $row 3 ('Category ' + (($row % 30) + 1))
        & $set $s $row 4 $(if ($row % 9 -eq 0) { 2500 } else { -1 * (($row * 17) % 180 + 3) })
        & $set $s $row 5 'Jan' ('TEXT(A' + $row + ',"mmm")')
        & $set $s $row 6 'Spending' ('IF(D' + $row + '>0,"Income",IF(ISNUMBER(MATCH(C' + $row + ',Accounts!$A$2:$A$12,0)),"Bill","Spending"))')
    }

    # 11. Mortgage history: loan terms stacked above a 360-row amortization table.
    $s = & $new 'Mortgage History'
    & $set $s 1 1 'Loan amount'; & $set $s 1 2 250000
    & $set $s 2 1 'Rate'; & $set $s 2 2 0.045
    & $set $s 3 1 'Term'; & $set $s 3 2 360
    foreach ($pair in @(@(1, 'Payment'), @(2, 'Date'), @(3, 'Amount'), @(4, 'Interest'), @(5, 'Principal'), @(6, 'Balance'))) { & $set $s 5 $pair[0] $pair[1] }
    for ($row = 6; $row -le 365; $row++) {
        if ($row -eq 6) { & $set $s $row 1 1; & $set $s $row 2 40000 } else { & $set $s $row 1 ($row - 5) ('A' + ($row - 1) + '+1'); & $set $s $row 2 40000 ('EDATE(B' + ($row - 1) + ',1)') }
        & $set $s $row 3 1266 'PMT($B$2/12,$B$3,-$B$1)'
        & $set $s $row 4 900 $(if ($row -eq 6) { '$B$1*$B$2/12' } else { 'F' + ($row - 1) + '*$B$2/12' })
        & $set $s $row 5 300 ('C' + $row + '-D' + $row)
        & $set $s $row 6 249000 $(if ($row -eq 6) { '$B$1-E6' } else { 'F' + ($row - 1) + '-E' + $row })
    }

    return Write-PilotTestXlsx -Path $Path -Sheets $sheets.ToArray()
}
