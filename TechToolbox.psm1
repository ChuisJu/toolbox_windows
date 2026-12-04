# TechToolbox - chargement du module
$script:TTModuleRoot = $PSScriptRoot
$script:TTConfig = $null
$script:TTConfigPath = $null
$script:TTPdc = $null

foreach ($f in Get-ChildItem -Path (Join-Path $PSScriptRoot 'Private'), (Join-Path $PSScriptRoot 'Public') -Filter '*.ps1' -Recurse) {
    try { . $f.FullName }
    catch { Write-Error "TechToolbox : impossible de charger $($f.Name) : $($_.Exception.Message)" }
}

Set-Alias -Name tt -Value Start-TechToolbox
Clear-TTOldLog
