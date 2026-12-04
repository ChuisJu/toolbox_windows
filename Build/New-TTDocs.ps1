<#
.SYNOPSIS
    Génère docs/Commandes.md à partir de l'aide intégrée des commandes (à relancer après chaque ajout).
.EXAMPLE
    .\Build\New-TTDocs.ps1
#>
param([string]$OutFile = (Join-Path $PSScriptRoot '..\docs\Commandes.md'))
$ErrorActionPreference = 'Stop'
$env:TECHTOOLBOX_CONFIG = Join-Path ([IO.Path]::GetTempPath()) 'tt-docs-absent.psd1'
Import-Module (Join-Path $PSScriptRoot '..\TechToolbox\TechToolbox.psd1') -Force
$mod = Get-Module TechToolbox
$catalog = & $mod { $script:TTCatalog }

$sb = New-Object System.Text.StringBuilder
$add = { param($t) [void]$sb.AppendLine($t) }
& $add "# Référence des commandes TechToolbox $($mod.Version)"
& $add ''
& $add '> Fichier généré par `Build/New-TTDocs.ps1` à partir de l''aide intégrée (`Get-Help <commande>`). Ne pas modifier à la main.'
& $add ''
& $add '## Sommaire'
& $add ''
foreach ($cat in $catalog.Keys) {
    & $add "- **$cat** : $(($catalog[$cat] | ForEach-Object { "[$_](#$($_.ToLower()))" }) -join ', ')"
}
foreach ($cat in $catalog.Keys) {
    & $add ''
    & $add "## $cat"
    foreach ($n in $catalog[$cat]) {
        $h = Get-Help $n -Full
        & $add ''
        & $add "### $n"
        & $add ''
        & $add (($h.Synopsis -replace '\s+', ' ').Trim())
        $desc = ($h.Description | ForEach-Object { $_.Text }) -join "`n"
        if ($desc) { & $add ''; foreach ($l in ($desc -split "`r?`n")) { & $add $l.Trim() } }
        & $add ''
        & $add '**Syntaxe**'
        & $add ''
        & $add '```powershell'
        foreach ($s in $h.Syntax.SyntaxItem) {
            $parts = foreach ($p in $s.Parameter) {
                $t = "-$($p.Name)"
                if ($p.ParameterValue -and $p.ParameterValue -ne 'SwitchParameter') { $t += " <$($p.ParameterValue)>" }
                if ($p.Required -ne 'true') { "[$t]" } else { $t }
            }
            & $add ("$n " + ($parts -join ' '))
        }
        & $add '```'
        $ex = @($h.Examples.Example)
        if ($ex.Count) {
            & $add ''
            & $add '**Exemples**'
            & $add ''
            & $add '```powershell'
            foreach ($e in $ex) {
                $code = ($e.Code -replace '^\s*PS [^>]*>\s*', '').Trim()
                $rem = (($e.Remarks | ForEach-Object { $_.Text }) -join ' ').Trim()
                & $add $code
                if ($rem) { foreach ($r in ($rem -split "`r?`n")) { if ($r.Trim()) { & $add "# $($r.Trim())" } } }
            }
            & $add '```'
        }
    }
}
[IO.File]::WriteAllText((Resolve-Path (Split-Path $OutFile)).Path + [IO.Path]::DirectorySeparatorChar + (Split-Path $OutFile -Leaf), $sb.ToString(), (New-Object Text.UTF8Encoding $false))
Write-Host "Documentation générée : $OutFile ($((Get-Command -Module TechToolbox).Count) commandes)"
