function ConvertTo-TTHtmlTable {
    param([object[]]$Rows)
    $enc = { param($v) [Net.WebUtility]::HtmlEncode([string]$v) }
    $props = @($Rows[0].PSObject.Properties | ForEach-Object Name)
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.Append('<table><tr>')
    foreach ($p in $props) { [void]$sb.Append("<th>$(& $enc $p)</th>") }
    [void]$sb.AppendLine('</tr>')
    foreach ($r in $Rows) {
        $cls = ''
        if ($r.PSObject.Properties['Resultat']) {
            if ($r.Resultat -eq 'KO') { $cls = ' class="ko"' } elseif ($r.Resultat -eq 'AVERT') { $cls = ' class="warn"' }
        } elseif ($r.PSObject.Properties['Alertes'] -and $r.Alertes) {
            $cls = ' class="warn"'
        }
        [void]$sb.Append("<tr$cls>")
        foreach ($p in $props) {
            $v = $r.$p
            if ($v -is [datetime]) { $v = $v.ToString('dd/MM/yyyy HH:mm') }
            elseif ($v -is [System.Collections.IEnumerable] -and $v -isnot [string]) { $v = ($v | ForEach-Object { "$_" }) -join ', ' }
            [void]$sb.Append("<td>$(& $enc $v)</td>")
        }
        [void]$sb.AppendLine('</tr>')
    }
    [void]$sb.Append('</table>')
    return $sb.ToString()
}

function Export-TTReport {
    <#
        Rapport HTML autonome (plusieurs sections) + un CSV par section.
        Lignes en anomalie colorées (propriété Resultat = KO/AVERT, ou Alertes non vide).
        Renvoie le chemin du fichier HTML.
    #>
    param(
        [Parameter(Mandatory)][string]$Title,
        [Parameter(Mandatory)][System.Collections.Specialized.OrderedDictionary]$Sections,
        [string]$BaseName,
        [switch]$Open,
        [switch]$NoCsv
    )
    $cfg = Get-TTConfig
    $dir = Expand-TTPath -Path $cfg.ReportPath -Create
    if (-not $BaseName) { $BaseName = ($Title -replace '[^\w\-]+', '_') }
    $stamp = Get-Date -Format 'yyyyMMdd_HHmm'
    $html = Join-Path $dir ('{0}_{1}.html' -f $BaseName, $stamp)

    $css = @'
<style>
body{font-family:Segoe UI,Calibri,Arial,sans-serif;margin:24px;color:#2b2b2b}
h1{color:#1A3C90;margin-bottom:0} .meta{color:#777;margin-top:4px}
h2{color:#1A3C90;border-bottom:2px solid #00A8B0;padding-bottom:4px;margin-top:32px}
table{border-collapse:collapse;font-size:13px;margin-top:8px}
th{background:#1A3C90;color:#fff;text-align:left;padding:6px 10px}
td{border-bottom:1px solid #e3e7ef;padding:5px 10px;vertical-align:top}
tr:nth-child(even) td{background:#f6f8fb}
tr.ko td{background:#fdecec !important} tr.warn td{background:#fff6e0 !important}
.empty{color:#2e7d32;font-style:italic}
</style>
'@
    $enc = { param($v) [Net.WebUtility]::HtmlEncode([string]$v) }
    $body = New-Object System.Text.StringBuilder
    [void]$body.AppendLine("<h1>$(& $enc $Title)</h1>")
    [void]$body.AppendLine("<p class='meta'>$(& $enc $cfg.Organisation) - généré le $(Get-Date -Format 'dd/MM/yyyy HH:mm') par $env:USERDOMAIN\$env:USERNAME sur $env:COMPUTERNAME</p>")

    foreach ($name in $Sections.Keys) {
        $rows = @($Sections[$name] | Where-Object { $_ })
        [void]$body.AppendLine("<h2>$(& $enc $name) ($($rows.Count))</h2>")
        if ($rows.Count -eq 0) {
            [void]$body.AppendLine("<p class='empty'>Rien à signaler.</p>")
            continue
        }
        [void]$body.AppendLine((ConvertTo-TTHtmlTable -Rows $rows))
        if (-not $NoCsv) {
            $csv = Join-Path $dir ('{0}_{1}_{2}.csv' -f $BaseName, ($name -replace '[^\w\-]+', '_'), $stamp)
            $rows | Export-Csv -LiteralPath $csv -NoTypeInformation -Delimiter ';' -Encoding UTF8
        }
    }
    $page = "<!DOCTYPE html><html lang='fr'><head><meta charset='utf-8'><title>$(& $enc $Title)</title>$css</head><body>$($body.ToString())</body></html>"
    [IO.File]::WriteAllText($html, $page, (New-Object Text.UTF8Encoding $true))
    Write-TTLog -Level Action -Message "Rapport généré : $html"
    if ($Open) { Invoke-Item -LiteralPath $html }
    return $html
}
