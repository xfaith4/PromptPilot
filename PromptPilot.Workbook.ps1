#Requires -Version 5.1
# Loaded by PromptPilot.Core.ps1. Dependency-free Excel workbook digest built on System.IO.Compression and System.Xml only.
# No UI, no network, no external modules. Reads .xlsx/.xlsm structure (sheets, headers, note rows, R1C1 formula
# patterns, validations, tables, defined names) and a masked sample of values so a model sees shape, not amounts.

if (-not ('System.IO.Compression.ZipArchive' -as [type])) { Add-Type -AssemblyName System.IO.Compression -ErrorAction Stop }
if (-not ('System.IO.Compression.ZipFile' -as [type])) { Add-Type -AssemblyName System.IO.Compression.FileSystem -ErrorAction Stop }

function Get-PilotColumnIndex {
    param([string]$Letters)
    $index = 0
    foreach ($ch in $Letters.ToUpperInvariant().ToCharArray()) { $index = ($index * 26) + ([int]$ch - 64) }
    return $index
}

function Get-PilotColumnName {
    param([int]$Index)
    $name = ''
    while ($Index -gt 0) {
        $Index--
        $name = [string][char](65 + ($Index % 26)) + $name
        $Index = [int][Math]::Floor($Index / 26)
    }
    return $name
}

function ConvertTo-PilotCellAddress {
    param([string]$Reference)
    $match = [regex]::Match($Reference, '^\$?([A-Za-z]{1,3})\$?(\d{1,7})$')
    if (-not $match.Success) { return $null }
    return @{ Column = (Get-PilotColumnIndex $match.Groups[1].Value); Row = [int]$match.Groups[2].Value }
}

function ConvertTo-PilotRangeInfo {
    param([string]$Reference)
    $parts = $Reference.Trim() -split ':'
    $first = ConvertTo-PilotCellAddress $parts[0]
    if ($null -eq $first) { return $null }
    $last = if ($parts.Count -gt 1) { ConvertTo-PilotCellAddress $parts[1] } else { $first }
    if ($null -eq $last) { $last = $first }
    $info = @{
        FirstColumn = [Math]::Min($first.Column, $last.Column); LastColumn = [Math]::Max($first.Column, $last.Column)
        FirstRow = [Math]::Min($first.Row, $last.Row); LastRow = [Math]::Max($first.Row, $last.Row)
    }
    $info.Count = ($info.LastColumn - $info.FirstColumn + 1) * ($info.LastRow - $info.FirstRow + 1)
    return $info
}

function Format-PilotRange {
    param([int]$FirstColumn, [int]$FirstRow, [int]$LastColumn, [int]$LastRow)
    $start = (Get-PilotColumnName $FirstColumn) + $FirstRow
    if ($FirstColumn -eq $LastColumn -and $FirstRow -eq $LastRow) { return $start }
    return $start + ':' + (Get-PilotColumnName $LastColumn) + $LastRow
}

function ConvertTo-PilotR1C1 {
    <#
    .SYNOPSIS
        Rewrites an A1-style formula relative to the cell that holds it, so identical fill-down formulas compare equal.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', '', Justification = 'Row and Column are read by the nested match evaluators.')]
    param([string]$Formula, [int]$Row, [int]$Column)
    if ([string]::IsNullOrEmpty($Formula)) { return $Formula }
    $rowPart = {
        param([bool]$Absolute, [int]$Target)
        if ($Absolute) { return 'R' + $Target }
        $delta = $Target - $Row
        if ($delta -eq 0) { return 'R' }
        return 'R[' + $delta + ']'
    }
    $columnPart = {
        param([bool]$Absolute, [int]$Target)
        if ($Absolute) { return 'C' + $Target }
        $delta = $Target - $Column
        if ($delta -eq 0) { return 'C' }
        return 'C[' + $delta + ']'
    }
    $cellPattern = '(?<![A-Za-z0-9_.])(\$?)([A-Z]{1,3})(\$?)(\d{1,7})(?![A-Za-z0-9_(])'
    $columnRangePattern = '(?<![A-Za-z0-9_.\]])(\$?)([A-Z]{1,3}):(\$?)([A-Z]{1,3})(?![A-Za-z0-9_(])'
    $rowRangePattern = '(?<![A-Za-z0-9_.\]])(\$?)(\d{1,7}):(\$?)(\d{1,7})(?![A-Za-z0-9_(])'
    $builder = [Text.StringBuilder]::new()
    # Leave string literals and quoted sheet names untouched; convert only the code between them.
    foreach ($segment in [regex]::Split($Formula, '("[^"]*"|''[^'']*'')')) {
        if ($segment.Length -gt 1 -and ($segment[0] -eq '"' -or $segment[0] -eq [char]39)) { $null = $builder.Append($segment); continue }
        $converted = [regex]::Replace($segment, $cellPattern, [Text.RegularExpressions.MatchEvaluator]{
                param($m)
                return (& $rowPart ($m.Groups[3].Value -eq '$') ([int]$m.Groups[4].Value)) + (& $columnPart ($m.Groups[1].Value -eq '$') (Get-PilotColumnIndex $m.Groups[2].Value))
            })
        $converted = [regex]::Replace($converted, $columnRangePattern, [Text.RegularExpressions.MatchEvaluator]{
                param($m)
                return (& $columnPart ($m.Groups[1].Value -eq '$') (Get-PilotColumnIndex $m.Groups[2].Value)) + ':' + (& $columnPart ($m.Groups[3].Value -eq '$') (Get-PilotColumnIndex $m.Groups[4].Value))
            })
        $converted = [regex]::Replace($converted, $rowRangePattern, [Text.RegularExpressions.MatchEvaluator]{
                param($m)
                return (& $rowPart ($m.Groups[1].Value -eq '$') ([int]$m.Groups[2].Value)) + ':' + (& $rowPart ($m.Groups[3].Value -eq '$') ([int]$m.Groups[4].Value))
            })
        $null = $builder.Append($converted)
    }
    return $builder.ToString()
}

function Resolve-PilotZipPath {
    param([string]$BaseDirectory, [string]$Target)
    if ($Target.StartsWith('/')) { return $Target.TrimStart('/') }
    $segments = [Collections.Generic.List[string]]::new()
    foreach ($segment in (($BaseDirectory.TrimEnd('/') + '/' + $Target) -split '/')) {
        if ($segment -eq '' -or $segment -eq '.') { continue }
        if ($segment -eq '..') { if ($segments.Count -gt 0) { $segments.RemoveAt($segments.Count - 1) }; continue }
        $segments.Add($segment)
    }
    return ($segments -join '/')
}

function Get-PilotZipXml {
    param($Archive, [string]$Path)
    $entry = $Archive.GetEntry($Path)
    if ($null -eq $entry) { return $null }
    $settings = [Xml.XmlReaderSettings]::new()
    $settings.DtdProcessing = [Xml.DtdProcessing]::Prohibit
    $settings.XmlResolver = $null
    $stream = $entry.Open()
    try {
        $reader = [Xml.XmlReader]::Create($stream, $settings)
        try { $document = [Xml.XmlDocument]::new(); $document.Load($reader); return $document } finally { $reader.Dispose() }
    }
    finally { $stream.Dispose() }
}

function Get-PilotXmlChildSet {
    param([Xml.XmlNode]$Node, [string]$LocalName)
    $items = [Collections.Generic.List[object]]::new()
    if ($null -eq $Node) { return $items }
    foreach ($child in $Node.ChildNodes) { if ($child.NodeType -eq 'Element' -and $child.LocalName -eq $LocalName) { $items.Add($child) } }
    return $items
}

function Get-PilotXmlChild {
    param([Xml.XmlNode]$Node, [string]$LocalName)
    $children = @(Get-PilotXmlChildSet $Node $LocalName)
    if ($children.Count -gt 0) { return $children[0] }
    return $null
}

function Get-PilotZipRelationshipMap {
    param($Archive, [string]$RelationshipPath, [string]$BaseDirectory)
    $map = @{}
    $document = Get-PilotZipXml $Archive $RelationshipPath
    if ($null -eq $document) { return $map }
    foreach ($relationship in @(Get-PilotXmlChildSet $document.DocumentElement 'Relationship')) {
        $map[$relationship.GetAttribute('Id')] = @{ Target = (Resolve-PilotZipPath $BaseDirectory $relationship.GetAttribute('Target')); Type = $relationship.GetAttribute('Type') }
    }
    return $map
}

function Get-PilotSharedStringTable {
    param($Archive)
    $strings = [Collections.Generic.List[string]]::new()
    $document = Get-PilotZipXml $Archive 'xl/sharedStrings.xml'
    if ($null -eq $document) { return $strings }
    foreach ($item in @(Get-PilotXmlChildSet $document.DocumentElement 'si')) {
        $builder = [Text.StringBuilder]::new()
        foreach ($text in $item.SelectNodes('.//*[local-name()="t"]')) { $null = $builder.Append($text.InnerText) }
        $strings.Add($builder.ToString())
    }
    return $strings
}

function Format-PilotDigestText {
    param([string]$Text, [int]$MaxLength = 40)
    $clean = ([string]$Text) -replace '\s+', ' '
    $clean = $clean.Trim()
    if ($clean.Length -gt $MaxLength) { $clean = $clean.Substring(0, $MaxLength - 3) + '...' }
    return $clean
}

function Format-PilotCellValue {
    param($Cell, [bool]$Mask)
    if ($null -eq $Cell) { return '' }
    if ($Cell.Kind -eq 'number') { if ($Mask) { return '#' } else { return $Cell.Value } }
    $text = [string]$Cell.Value
    if ($Mask -and $text -match '\d' -and $text -match '^[\s\d.,\-+()$%]+$') { return '#' }
    return Format-PilotDigestText $text 30
}

function Read-PilotWorksheet {
    param($Archive, [string]$Path, $SharedStrings, [int]$MaxCells)
    $document = Get-PilotZipXml $Archive $Path
    if ($null -eq $document) { throw ('Worksheet part missing from workbook: ' + $Path) }
    $root = $document.DocumentElement
    $sheet = @{
        Dimension = ''; Rows = [Collections.Generic.SortedDictionary[int, object]]::new(); Formulas = @{}; FormulaCount = 0
        Validations = [Collections.Generic.List[object]]::new(); TableParts = 0; Frozen = ''; MergedRanges = 0
        ConditionalFormats = 0; AutoFilter = $false; MaxRow = 0; MaxColumn = 0; CellCount = 0; ScanStoppedAtRow = 0
    }
    $sharedPatterns = @{}
    $dimension = Get-PilotXmlChild $root 'dimension'
    if ($null -ne $dimension) { $sheet.Dimension = $dimension.GetAttribute('ref') }
    $views = Get-PilotXmlChild $root 'sheetViews'
    if ($null -ne $views) {
        foreach ($view in @(Get-PilotXmlChildSet $views 'sheetView')) {
            $pane = Get-PilotXmlChild $view 'pane'
            if ($null -ne $pane -and $pane.GetAttribute('state') -eq 'frozen') { $sheet.Frozen = $pane.GetAttribute('topLeftCell') }
        }
    }
    $merged = Get-PilotXmlChild $root 'mergeCells'
    if ($null -ne $merged) { $sheet.MergedRanges = @(Get-PilotXmlChildSet $merged 'mergeCell').Count }
    $sheet.ConditionalFormats = @(Get-PilotXmlChildSet $root 'conditionalFormatting').Count
    $sheet.AutoFilter = ($null -ne (Get-PilotXmlChild $root 'autoFilter'))
    $tables = Get-PilotXmlChild $root 'tableParts'
    if ($null -ne $tables) { $sheet.TableParts = @(Get-PilotXmlChildSet $tables 'tablePart').Count }
    $validations = Get-PilotXmlChild $root 'dataValidations'
    if ($null -ne $validations) {
        foreach ($validation in @(Get-PilotXmlChildSet $validations 'dataValidation')) {
            $formula1 = Get-PilotXmlChild $validation 'formula1'
            $formula2 = Get-PilotXmlChild $validation 'formula2'
            $sheet.Validations.Add(@{
                    Type = $validation.GetAttribute('type'); Range = $validation.GetAttribute('sqref'); Operator = $validation.GetAttribute('operator')
                    Formula1 = $(if ($null -ne $formula1) { $formula1.InnerText } else { '' }); Formula2 = $(if ($null -ne $formula2) { $formula2.InnerText } else { '' })
                })
        }
    }
    $sheetData = Get-PilotXmlChild $root 'sheetData'
    if ($null -eq $sheetData) { return $sheet }
    foreach ($row in @(Get-PilotXmlChildSet $sheetData 'row')) {
        if ($sheet.CellCount -ge $MaxCells) { $sheet.ScanStoppedAtRow = $sheet.MaxRow; break }
        $rowNumber = 0
        if ($row.HasAttribute('r')) { $rowNumber = [int]$row.GetAttribute('r') } else { $rowNumber = $sheet.MaxRow + 1 }
        $cells = @{}
        foreach ($cell in @(Get-PilotXmlChildSet $row 'c')) {
            $address = ConvertTo-PilotCellAddress $cell.GetAttribute('r')
            if ($null -eq $address) { continue }
            $sheet.CellCount++
            if ($address.Column -gt $sheet.MaxColumn) { $sheet.MaxColumn = $address.Column }
            $type = $cell.GetAttribute('t')
            $valueNode = Get-PilotXmlChild $cell 'v'
            $rawValue = $(if ($null -ne $valueNode) { $valueNode.InnerText } else { '' })
            $value = $rawValue
            $kind = 'number'
            switch ($type) {
                's' { $kind = 'text'; $index = 0; if ([int]::TryParse($rawValue, [ref]$index) -and $index -ge 0 -and $index -lt $SharedStrings.Count) { $value = $SharedStrings[$index] } else { $value = '' } }
                'inlineStr' { $kind = 'text'; $inline = Get-PilotXmlChild $cell 'is'; $value = $(if ($null -ne $inline) { $inline.InnerText } else { '' }) }
                'str' { $kind = 'text' }
                'b' { $kind = 'text'; $value = $(if ($rawValue -eq '1') { 'TRUE' } else { 'FALSE' }) }
                'e' { $kind = 'error' }
                default { if ($rawValue -eq '') { $kind = 'empty' } }
            }
            $formulaNode = Get-PilotXmlChild $cell 'f'
            $hasFormula = $false
            $cellPattern = ''
            if ($null -ne $formulaNode) {
                $hasFormula = $true
                $formulaText = $formulaNode.InnerText
                $sharedIndex = $formulaNode.GetAttribute('si')
                if ($formulaText -ne '') {
                    $pattern = '=' + (ConvertTo-PilotR1C1 $formulaText $address.Row $address.Column)
                    $cellPattern = $pattern
                    if ($formulaNode.GetAttribute('t') -eq 'shared' -and $sharedIndex -ne '') { $sharedPatterns[$sharedIndex] = $pattern }
                    $range = $null
                    if ($formulaNode.GetAttribute('t') -eq 'shared' -and $formulaNode.GetAttribute('ref') -ne '') { $range = ConvertTo-PilotRangeInfo $formulaNode.GetAttribute('ref') }
                    if ($null -eq $range) { $range = @{ FirstColumn = $address.Column; LastColumn = $address.Column; FirstRow = $address.Row; LastRow = $address.Row; Count = 1 } }
                    if ($sheet.Formulas.ContainsKey($pattern)) {
                        $group = $sheet.Formulas[$pattern]
                        $group.Count += $range.Count
                        $group.FirstColumn = [Math]::Min($group.FirstColumn, $range.FirstColumn); $group.LastColumn = [Math]::Max($group.LastColumn, $range.LastColumn)
                        $group.FirstRow = [Math]::Min($group.FirstRow, $range.FirstRow); $group.LastRow = [Math]::Max($group.LastRow, $range.LastRow)
                    }
                    else { $sheet.Formulas[$pattern] = @{ Pattern = $pattern; Count = $range.Count; FirstColumn = $range.FirstColumn; LastColumn = $range.LastColumn; FirstRow = $range.FirstRow; LastRow = $range.LastRow; Order = $sheet.Formulas.Count } }
                    $sheet.FormulaCount += $range.Count
                }
                elseif ($sharedIndex -ne '' -and $sharedPatterns.ContainsKey($sharedIndex)) { $cellPattern = $sharedPatterns[$sharedIndex] }
            }
            if ($kind -eq 'empty' -and -not $hasFormula) { continue }
            $cells[$address.Column] = @{ Kind = $kind; Value = $value; Formula = $hasFormula; Pattern = $cellPattern }
        }
        if ($cells.Count -gt 0) {
            $sheet.Rows[$rowNumber] = $cells
            if ($rowNumber -gt $sheet.MaxRow) { $sheet.MaxRow = $rowNumber }
        }
    }
    return $sheet
}

function Get-PilotHeaderRow {
    # The header is the first row holding at least two typed (non-formula) text cells.
    param($Data)
    foreach ($rowNumber in $Data.Rows.Keys) {
        $textCells = @($Data.Rows[$rowNumber].Values | Where-Object { $_.Kind -eq 'text' -and -not $_.Formula -and ([string]$_.Value).Trim() -ne '' })
        if ($textCells.Count -ge 2) { return [int]$rowNumber }
    }
    return 0
}

function ConvertTo-PilotWorkbookFinding {
    param([string]$Rule, [string]$SheetName, [string]$Range, [string]$Message)
    return @{ Rule = $Rule; Sheet = $SheetName; Range = $Range; Message = $Message; Text = ('[' + $Rule + '] ' + $SheetName + '!' + $Range + ': ' + $Message) }
}

function Get-PilotWorkbookLint {
    <#
    .SYNOPSIS
        Deterministic lint over parsed worksheets, run locally before any model call.
    .DESCRIPTION
        Flags the structural problems a reviewer would otherwise have to rediscover: fixed-height ranges that stop
        growing, row-by-row links to another sheet by position, columns that mix formula patterns or have typed values
        among formulas, text among numbers, and cached error values. Messages name cells and patterns, never amounts.
    #>
    param([Parameter(Mandatory)]$Sheets, [bool]$MaskValues = $true)
    $findings = [Collections.Generic.List[object]]::new()
    $fixedRowsPattern = 'R(\d+)C(?:\d+|\[-?\d+\])?:R(\d+)C(?:\d+|\[-?\d+\])?'
    $positionalLinkPattern = '!R(?:\[-?\d+\])?C(?:\d+|\[-?\d+\])?(?![\[\d:])'
    foreach ($sheet in $Sheets) {
        $data = $sheet.Data
        $sheetName = [string]$sheet.Name
        $headerRow = Get-PilotHeaderRow $data
        $headers = @{}
        if ($headerRow -gt 0) { foreach ($column in $data.Rows[$headerRow].Keys) { $headers[$column] = Format-PilotDigestText ([string]$data.Rows[$headerRow][$column].Value) 30 } }
        $groups = @($data.Formulas.Values | Sort-Object -Property @{ Expression = { $_.FirstColumn } }, @{ Expression = { $_.FirstRow } }, @{ Expression = { $_.Order } })
        foreach ($group in $groups) {
            $range = Format-PilotRange $group.FirstColumn $group.FirstRow $group.LastColumn $group.LastRow
            $fixedBlocks = @(foreach ($match in [regex]::Matches($group.Pattern, $fixedRowsPattern)) { if ($match.Groups[1].Value -ne $match.Groups[2].Value) { 'rows ' + $match.Groups[1].Value + '-' + $match.Groups[2].Value } })
            if ($fixedBlocks.Count -gt 0) {
                $findings.Add((ConvertTo-PilotWorkbookFinding 'fixed-rows' $sheetName $range ('fixed-height range (' + (($fixedBlocks | Select-Object -Unique) -join ', ') + ') in ' + (Format-PilotDigestText $group.Pattern 120) + '; it will not grow when rows are added below. A table column or whole-column reference does.')))
            }
            if ($group.Count -ge 2 -and [regex]::IsMatch($group.Pattern, $positionalLinkPattern)) {
                $findings.Add((ConvertTo-PilotWorkbookFinding 'positional-link' $sheetName $range ('links row-by-row to another sheet by position in ' + (Format-PilotDigestText $group.Pattern 120) + '; a lookup by key (XLOOKUP, INDEX/MATCH or a table column) survives sorting and inserted rows.')))
            }
        }
        $columns = @{}
        foreach ($rowNumber in $data.Rows.Keys) {
            if ($rowNumber -le $headerRow) { continue }
            $cells = $data.Rows[$rowNumber]
            foreach ($column in $cells.Keys) {
                if (-not $columns.ContainsKey($column)) { $columns[$column] = [Collections.Generic.List[object]]::new() }
                $cell = $cells[$column]
                $columns[$column].Add(@{ Row = [int]$rowNumber; Kind = $cell.Kind; Value = $cell.Value; Formula = [bool]$cell.Formula; Pattern = [string]$cell.Pattern })
            }
        }
        foreach ($column in @($columns.Keys | Sort-Object)) {
            $entries = @($columns[$column] | Sort-Object -Property @{ Expression = { $_.Row } })
            $label = $(if ($headers.ContainsKey($column)) { ' "' + $headers[$column] + '"' } else { '' })
            $errorCells = @($entries | Where-Object { $_.Kind -eq 'error' })
            if ($errorCells.Count -gt 0) {
                $values = @($errorCells | ForEach-Object { [string]$_.Value } | Where-Object { $_ -ne '' } | Select-Object -Unique -First 4)
                $findings.Add((ConvertTo-PilotWorkbookFinding 'errors' $sheetName (Format-PilotRange $column $errorCells[0].Row $column $errorCells[-1].Row) ('column' + $label + ' holds ' + $errorCells.Count + ' error value' + $(if ($errorCells.Count -ne 1) { 's' } else { '' }) + $(if ($values.Count -gt 0) { ' (' + ($values -join ', ') + ')' } else { '' }) + '; a formula is broken or divides by an empty cell.')))
            }
            $formulaCells = @($entries | Where-Object { $_.Formula -and $_.Pattern -ne '' })
            $valueCells = @($entries | Where-Object { -not $_.Formula -and $_.Kind -in @('number', 'text') })
            if ($formulaCells.Count -ge 2) {
                $firstFormulaRow = $formulaCells[0].Row
                $lastFormulaRow = $formulaCells[-1].Row
                $tally = [ordered]@{}
                foreach ($cell in $formulaCells) { if (-not $tally.Contains($cell.Pattern)) { $tally[$cell.Pattern] = [Collections.Generic.List[int]]::new() }; $tally[$cell.Pattern].Add($cell.Row) }
                $distinct = [Collections.Generic.List[string]]::new()
                foreach ($pattern in $tally.Keys) {
                    $rows = $tally[$pattern]
                    if ($rows.Count -ge 2) { $distinct.Add($pattern); continue }
                    # A lone formula (a total row, say) only counts when it interrupts another pattern's fill range.
                    foreach ($other in $tally.Keys) {
                        if ($other -eq $pattern) { continue }
                        $otherRows = @($tally[$other])
                        $low = ($otherRows | Measure-Object -Minimum).Minimum
                        $high = ($otherRows | Measure-Object -Maximum).Maximum
                        if ($rows[0] -gt $low -and $rows[0] -lt $high) { $distinct.Add($pattern); break }
                    }
                }
                if ($distinct.Count -ge 2) {
                    $summary = @(foreach ($pattern in ($distinct | Select-Object -First 4)) { (Format-PilotDigestText $pattern 80) + ' in ' + $tally[$pattern].Count + ' cell' + $(if ($tally[$pattern].Count -ne 1) { 's' } else { '' }) + ' from row ' + $tally[$pattern][0] })
                    $findings.Add((ConvertTo-PilotWorkbookFinding 'mixed-formulas' $sheetName (Format-PilotRange $column $firstFormulaRow $column $lastFormulaRow) ('column' + $label + ' mixes ' + $distinct.Count + ' formula patterns: ' + ($summary -join '; ') + $(if ($distinct.Count -gt 4) { '; ...' } else { '' }) + '. One pattern filled down is easier to trust.')))
                }
                $typed = @($valueCells | Where-Object { $_.Row -gt $firstFormulaRow -and $_.Row -lt $lastFormulaRow })
                if ($typed.Count -gt 0) {
                    $rowList = @($typed | Select-Object -First 6 | ForEach-Object { [string]$_.Row })
                    $findings.Add((ConvertTo-PilotWorkbookFinding 'typed-over-formulas' $sheetName (Format-PilotRange $column $typed[0].Row $column $typed[-1].Row) ('column' + $label + ' has ' + $typed.Count + ' typed value' + $(if ($typed.Count -ne 1) { 's' } else { '' }) + ' inside the formula range (row' + $(if ($typed.Count -ne 1) { 's ' } else { ' ' }) + ($rowList -join ', ') + $(if ($typed.Count -gt 6) { ', ...' } else { '' }) + '); a formula was probably overwritten.')))
                }
            }
            $numbers = @($valueCells | Where-Object { $_.Kind -eq 'number' })
            $texts = @($valueCells | Where-Object { $_.Kind -eq 'text' -and ([string]$_.Value).Trim() -ne '' })
            if ($numbers.Count -ge 2 -and $texts.Count -ge 1 -and $texts.Count -le $numbers.Count) {
                $example = Format-PilotCellValue $texts[0] $MaskValues
                $findings.Add((ConvertTo-PilotWorkbookFinding 'text-in-numbers' $sheetName (Format-PilotRange $column $texts[0].Row $column $texts[-1].Row) ('column' + $label + ' has ' + $texts.Count + ' text value' + $(if ($texts.Count -ne 1) { 's' } else { '' }) + ' among ' + $numbers.Count + ' numbers, e.g. "' + $example + '" at ' + (Get-PilotColumnName $column) + $texts[0].Row + '; arithmetic over this column will skip or fail on them.')))
            }
        }
    }
    return $findings
}

function Get-PilotWorkbookDigest {
    <#
    .SYNOPSIS
        Builds a compact, deduplicated structural description of an .xlsx/.xlsm workbook without any external module.
    .DESCRIPTION
        Reads the OOXML package directly. Emits sheet inventory, header rows, author note rows, formula patterns in R1C1
        form with the range each fills, data validations, tables, defined names and a short masked sample of values.
        Amounts are masked by default so finance workbooks can be described to a model without sending balances.
        A Findings section at the end lists what the deterministic lint checks (Get-PilotWorkbookLint) flagged.
    #>
    param([Parameter(Mandatory)][string]$Path, [int]$SnapshotRows = 3, [bool]$MaskValues = $true,
        [int]$MaxPatternsPerSheet = 40, [int]$MaxCellsPerSheet = 250000, [int]$MaxValidationsPerSheet = 20,
        [bool]$Lint = $true, [int]$MaxFindings = 40)
    $file = Get-Item -LiteralPath $Path -ErrorAction Stop
    $archive = $null
    try {
        try { $archive = [IO.Compression.ZipFile]::OpenRead($file.FullName) }
        catch { throw 'The workbook could not be opened. Choose a valid, unencrypted .xlsx or .xlsm file.' }
        $workbookXml = Get-PilotZipXml $archive 'xl/workbook.xml'
        if ($null -eq $workbookXml) { throw 'The workbook could not be opened. Choose a valid, unencrypted .xlsx or .xlsm file.' }
        $relationships = Get-PilotZipRelationshipMap $archive 'xl/_rels/workbook.xml.rels' 'xl'
        $sharedStrings = @(Get-PilotSharedStringTable $archive)
        $definedNames = [Collections.Generic.List[object]]::new()
        $namesNode = Get-PilotXmlChild $workbookXml.DocumentElement 'definedNames'
        if ($null -ne $namesNode) {
            foreach ($name in @(Get-PilotXmlChildSet $namesNode 'definedName')) {
                if ($name.GetAttribute('name').StartsWith('_xlnm.')) { continue }
                $definedNames.Add(@{ Name = $name.GetAttribute('name'); Refers = $name.InnerText })
            }
        }
        $sheets = [Collections.Generic.List[object]]::new()
        $sheetsNode = Get-PilotXmlChild $workbookXml.DocumentElement 'sheets'
        $totalFormulas = 0; $totalTables = 0
        foreach ($sheetNode in @(Get-PilotXmlChildSet $sheetsNode 'sheet')) {
            $relationshipId = ''
            foreach ($attribute in $sheetNode.Attributes) { if ($attribute.LocalName -eq 'id') { $relationshipId = $attribute.Value } }
            if (-not $relationships.ContainsKey($relationshipId)) { continue }
            $partPath = $relationships[$relationshipId].Target
            $data = Read-PilotWorksheet $archive $partPath $sharedStrings $MaxCellsPerSheet
            $partName = [IO.Path]::GetFileName($partPath)
            $partDirectory = $partPath.Substring(0, $partPath.Length - $partName.Length).TrimEnd('/')
            $tables = [Collections.Generic.List[object]]::new()
            foreach ($relationship in (Get-PilotZipRelationshipMap $archive ($partDirectory + '/_rels/' + $partName + '.rels') $partDirectory).Values) {
                if ($relationship.Type -notlike '*/table') { continue }
                $tableXml = Get-PilotZipXml $archive $relationship.Target
                if ($null -ne $tableXml) { $tables.Add(@{ Name = $tableXml.DocumentElement.GetAttribute('displayName'); Range = $tableXml.DocumentElement.GetAttribute('ref') }) }
            }
            $totalFormulas += $data.FormulaCount
            $totalTables += $tables.Count
            $sheets.Add(@{ Name = $sheetNode.GetAttribute('name'); Hidden = ($sheetNode.GetAttribute('state') -in @('hidden', 'veryHidden')); Data = $data; Tables = $tables })
        }
    }
    finally { if ($null -ne $archive) { $archive.Dispose() } }

    $lines = [Collections.Generic.List[string]]::new()
    $lines.Add(('Workbook digest: {0} ({1:N0} KB; {2} sheets; {3:N0} formulas; {4} tables; {5} defined names; {6})' -f $file.Name, [Math]::Ceiling($file.Length / 1024), $sheets.Count, $totalFormulas, $totalTables, $definedNames.Count, $(if ($MaskValues) { 'numbers masked as #' } else { 'values unmasked' })))
    $lines.Add('Structure only: each sheet lists its header row, note rows, every distinct formula pattern in R1C1 form with the range it fills, validations and a few sample rows.' + $(if ($Lint) { ' A Findings section at the end lists what deterministic checks flagged (fragile references, inconsistent formula columns, text among numbers, error values).' } else { '' }))
    if ($definedNames.Count -gt 0) {
        $lines.Add('Defined names:')
        foreach ($name in ($definedNames | Select-Object -First 30)) { $lines.Add('  ' + $name.Name + ' = ' + (Format-PilotDigestText $name.Refers 80)) }
        if ($definedNames.Count -gt 30) { $lines.Add('  ... ' + ($definedNames.Count - 30) + ' more defined names') }
    }
    foreach ($sheet in $sheets) {
        $data = $sheet.Data
        $lines.Add('')
        $lines.Add('## Sheet "' + $sheet.Name + '"' + $(if ($sheet.Hidden) { ' [hidden]' } else { '' }))
        $facts = [Collections.Generic.List[string]]::new()
        $facts.Add($(if ($data.Dimension) { 'range ' + $data.Dimension } else { 'range ' + (Format-PilotRange 1 1 ([Math]::Max(1, $data.MaxColumn)) ([Math]::Max(1, $data.MaxRow))) }))
        $facts.Add(('{0:N0} rows x {1} columns used' -f $data.MaxRow, $data.MaxColumn))
        $facts.Add(('{0:N0} formulas' -f $data.FormulaCount))
        if ($sheet.Tables.Count -gt 0) { $facts.Add($sheet.Tables.Count.ToString() + ' table' + $(if ($sheet.Tables.Count -ne 1) { 's' } else { '' })) }
        if ($data.Frozen) { $facts.Add('frozen at ' + $data.Frozen) }
        if ($data.AutoFilter) { $facts.Add('autofilter') }
        if ($data.MergedRanges -gt 0) { $facts.Add($data.MergedRanges.ToString() + ' merged ranges') }
        if ($data.ConditionalFormats -gt 0) { $facts.Add($data.ConditionalFormats.ToString() + ' conditional formats') }
        if ($data.ScanStoppedAtRow -gt 0) { $facts.Add('scan stopped after row ' + $data.ScanStoppedAtRow) }
        $lines.Add(($facts -join '; '))
        foreach ($table in $sheet.Tables) { $lines.Add('Table ' + $table.Name + ' (' + $table.Range + ')') }
        $headerRow = Get-PilotHeaderRow $data
        $notes = [Collections.Generic.List[string]]::new()
        foreach ($rowNumber in $data.Rows.Keys) {
            $cells = $data.Rows[$rowNumber]
            $textCells = @($cells.Values | Where-Object { $_.Kind -eq 'text' -and -not $_.Formula -and ([string]$_.Value).Trim() -ne '' })
            if ($rowNumber -eq $headerRow) {
                $columns = @($cells.Keys | Sort-Object)
                $headers = @(foreach ($column in ($columns | Select-Object -First 30)) { Format-PilotDigestText ([string]$cells[$column].Value) 40 })
                $lines.Add('Header (row ' + $rowNumber + '): ' + ($headers -join ' | ') + $(if ($columns.Count -gt 30) { ' | ... ' + ($columns.Count - 30) + ' more' } else { '' }))
                continue
            }
            if ($cells.Count -eq 1 -and $textCells.Count -eq 1 -and ([string]$textCells[0].Value).Trim().Length -ge 25 -and $notes.Count -lt 5) {
                $notes.Add('  row ' + $rowNumber + ': "' + (Format-PilotDigestText ([string]$textCells[0].Value) 160) + '"')
            }
        }
        if ($notes.Count -gt 0) { $lines.Add('Notes:'); foreach ($note in $notes) { $lines.Add($note) } }
        if ($data.Formulas.Count -gt 0) {
            $lines.Add('Formulas (' + $data.Formulas.Count + ' distinct pattern' + $(if ($data.Formulas.Count -ne 1) { 's' } else { '' }) + '):')
            $groups = @($data.Formulas.Values | Sort-Object -Property @{ Expression = { $_.FirstColumn } }, @{ Expression = { $_.FirstRow } }, @{ Expression = { $_.Order } })
            foreach ($group in ($groups | Select-Object -First $MaxPatternsPerSheet)) {
                $range = Format-PilotRange $group.FirstColumn $group.FirstRow $group.LastColumn $group.LastRow
                $lines.Add('  ' + $range + ' (' + $group.Count + ' cell' + $(if ($group.Count -ne 1) { 's' } else { '' }) + '): ' + (Format-PilotDigestText $group.Pattern 200))
            }
            if ($groups.Count -gt $MaxPatternsPerSheet) { $lines.Add('  ... ' + ($groups.Count - $MaxPatternsPerSheet) + ' more formula patterns') }
        }
        if ($data.Validations.Count -gt 0) {
            $lines.Add('Validations:')
            foreach ($validation in ($data.Validations | Select-Object -First $MaxValidationsPerSheet)) {
                $rule = $validation.Formula1
                if ($validation.Formula2) { $rule += ' .. ' + $validation.Formula2 }
                if ($validation.Operator) { $rule = $validation.Operator + ' ' + $rule }
                $lines.Add('  ' + $(if ($validation.Type) { $validation.Type } else { 'any' }) + ' ' + $validation.Range + ': ' + (Format-PilotDigestText $rule 120))
            }
            if ($data.Validations.Count -gt $MaxValidationsPerSheet) { $lines.Add('  ... ' + ($data.Validations.Count - $MaxValidationsPerSheet) + ' more validations') }
        }
        if ($SnapshotRows -gt 0) {
            $sampleRows = @($data.Rows.Keys | Where-Object { $_ -gt $headerRow } | Select-Object -First $SnapshotRows)
            if ($sampleRows.Count -gt 0) {
                $lines.Add('Sample rows' + $(if ($MaskValues) { ' (numbers masked as #)' } else { '' }) + ':')
                foreach ($rowNumber in $sampleRows) {
                    $cells = $data.Rows[$rowNumber]
                    $firstColumn = [int]($cells.Keys | Measure-Object -Minimum).Minimum
                    $lastColumn = [int]([Math]::Min(($cells.Keys | Measure-Object -Maximum).Maximum, $firstColumn + 29))
                    $values = @(for ($column = $firstColumn; $column -le $lastColumn; $column++) { if ($cells.ContainsKey($column)) { Format-PilotCellValue $cells[$column] $MaskValues } else { '' } })
                    $lines.Add('  row ' + $rowNumber + ' from ' + (Get-PilotColumnName $firstColumn) + ': ' + ($values -join ' | '))
                }
            }
        }
    }
    $findings = @()
    if ($Lint) {
        $findings = @(Get-PilotWorkbookLint -Sheets $sheets -MaskValues $MaskValues)
        if ($findings.Count -gt 0) {
            $lines.Add('')
            $lines.Add('## Findings (' + $findings.Count + ' from deterministic checks; prioritise and explain rather than re-derive)')
            foreach ($finding in ($findings | Select-Object -First $MaxFindings)) { $lines.Add('  ' + $finding.Text) }
            if ($findings.Count -gt $MaxFindings) { $lines.Add('  ... ' + ($findings.Count - $MaxFindings) + ' more findings') }
        }
    }
    return @{ Text = ($lines -join "`n"); SheetCount = $sheets.Count; FormulaCount = $totalFormulas; TableCount = $totalTables; DefinedNameCount = $definedNames.Count; Sheets = @($sheets | ForEach-Object { $_.Name }); Findings = $findings; FindingCount = $findings.Count }
}

function Read-PilotWorkbookAttachment {
    param([Parameter(Mandatory)]$File, [int]$MaxBytes = 8388608, [int]$MaxCharacters = 20000)
    if ($File.Length -gt $MaxBytes) { throw ('The workbook is larger than {0} MB. Save a smaller copy to include its digest.' -f [int]($MaxBytes / 1048576)) }
    $digest = Get-PilotWorkbookDigest -Path $File.FullName
    $text = $digest.Text
    $length = $text.Length
    if ($length -gt $MaxCharacters) { $text = $text.Substring(0, $MaxCharacters) }
    return @{ Path = $File.FullName; Name = $File.Name; Text = $text; OriginalCharacters = $length; IncludedCharacters = $text.Length; Truncated = ($length -gt $MaxCharacters); Kind = 'Workbook'; SheetCount = $digest.SheetCount; FormulaCount = $digest.FormulaCount; FindingCount = $digest.FindingCount }
}
