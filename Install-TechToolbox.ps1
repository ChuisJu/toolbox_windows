<#
.SYNOPSIS
    Installe (ou met à jour) le module TechToolbox.
.DESCRIPTION
    - Copie le module dans le dossier des modules PowerShell (utilisateur ou tous les utilisateurs)
    - Débloque les fichiers (Zone.Identifier) pour la stratégie RemoteSigned
    - Optionnel : crée le fichier de configuration de l'organisation et un raccourci sur le Bureau
    Fonctionne depuis un partage réseau : \\srv\it$\TechToolbox\Install-TechToolbox.ps1
.EXAMPLE
    .\Install-TechToolbox.ps1
.EXAMPLE
    .\Install-TechToolbox.ps1 -Scope AllUsers -WithConfig -Shortcut
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [ValidateSet('CurrentUser', 'AllUsers')][string]$Scope = 'CurrentUser',
    [string]$Source = (Join-Path $PSScriptRoot 'TechToolbox'),
    [switch]$WithConfig,
    [switch]$Shortcut
)
$ErrorActionPreference = 'Stop'
$manifest = Import-PowerShellDataFile (Join-Path $Source 'TechToolbox.psd1')
$version = $manifest.ModuleVersion

$isAdmin = (New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($Scope -eq 'AllUsers' -and -not $isAdmin) { throw 'Installation pour tous les utilisateurs : console administrateur requise.' }

$root = if ($Scope -eq 'AllUsers') { Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules' }
        else { Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'WindowsPowerShell\Modules' }
$dest = Join-Path $root "TechToolbox\$version"

if ($PSCmdlet.ShouldProcess($dest, "Installer TechToolbox $version")) {
    if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
    New-Item $dest -ItemType Directory -Force | Out-Null
    Copy-Item (Join-Path $Source '*') -Destination $dest -Recurse -Force
    Get-ChildItem $dest -Recurse -File | Unblock-File
    Write-Host "Module installé : $dest" -ForegroundColor Green
}

if ($WithConfig) {
    $cfg = Join-Path $env:ProgramData 'TechToolbox\TechToolbox.config.psd1'
    if (Test-Path $cfg) { Write-Host "Configuration existante conservée : $cfg" }
    elseif ($PSCmdlet.ShouldProcess($cfg, 'Créer la configuration')) {
        New-Item (Split-Path $cfg) -ItemType Directory -Force | Out-Null
        Copy-Item (Join-Path $Source 'Config\TechToolbox.config.psd1') $cfg
        Write-Host "Configuration créée, à personnaliser : $cfg" -ForegroundColor Yellow
    }
}

if ($Shortcut -and $PSCmdlet.ShouldProcess('Bureau', 'Créer le raccourci TechToolbox')) {
    $lnk = Join-Path ([Environment]::GetFolderPath('Desktop')) 'TechToolbox.lnk'
    $ws = New-Object -ComObject WScript.Shell
    $s = $ws.CreateShortcut($lnk)
    $s.TargetPath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"
    $s.Arguments = '-NoProfile -ExecutionPolicy Bypass -NoExit -Command "Import-Module TechToolbox; Start-TechToolbox"'
    $s.IconLocation = "$env:SystemRoot\System32\imageres.dll,109"
    $s.Description = 'Boîte à outils du technicien'
    $s.Save()
    # Coche « Exécuter en tant qu'administrateur » (octet 0x15, bit 0x20)
    $bytes = [IO.File]::ReadAllBytes($lnk); $bytes[0x15] = $bytes[0x15] -bor 0x20; [IO.File]::WriteAllBytes($lnk, $bytes)
    Write-Host "Raccourci créé : $lnk" -ForegroundColor Green
}

Write-Host "`nPour démarrer :  Import-Module TechToolbox ; tt" -ForegroundColor Cyan
