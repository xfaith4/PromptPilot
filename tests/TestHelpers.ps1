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
