function Get-TTConfig {
    <#
    .SYNOPSIS
        Renvoie la configuration active (défauts du module + fichier de l'organisation).
    .DESCRIPTION
        Ordre de recherche du fichier de l'organisation :
          1. Chemin passé à Set-TTConfig -Path
          2. Variable d'environnement TECHTOOLBOX_CONFIG
          3. %ProgramData%\TechToolbox\TechToolbox.config.psd1
        Les clés absentes du fichier gardent leur valeur par défaut.
    .EXAMPLE
        (Get-TTConfig).AD.UserOU
    .EXAMPLE
        Get-TTConfig -Source
    #>
    [CmdletBinding()]
    param([switch]$Source, [switch]$Reload)
    if ($Reload) { $script:TTConfig = $null }
    if (-not $script:TTConfig) {
        $default = Import-PowerShellDataFile -Path (Join-Path $script:TTModuleRoot 'Config\TechToolbox.config.psd1')
        $cfg = $default
        $script:TTConfigSource = 'Défauts du module'
        $candidates = @()
        if ($script:TTConfigPath) { $candidates += $script:TTConfigPath }
        $candidates += Get-TTConfigCandidatePath
        foreach ($p in $candidates) {
            if ($p -and (Test-Path -LiteralPath $p)) {
                $override = Import-PowerShellDataFile -Path $p
                $cfg = Merge-TTHashtable -Base $default -Override $override
                $script:TTConfigSource = $p
                break
            }
        }
        $script:TTConfig = $cfg
    }
    if ($Source) { return $script:TTConfigSource }
    return $script:TTConfig
}

function Set-TTConfig {
    <#
    .SYNOPSIS
        Charge un autre fichier de configuration pour la session (ex. un fichier par client).
    .EXAMPLE
        Set-TTConfig -Path \\srv\it$\TechToolbox\ClientA.psd1
    .EXAMPLE
        Set-TTConfig -Reset
    #>
    [CmdletBinding(DefaultParameterSetName = 'Path')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Path')][string]$Path,
        [Parameter(Mandatory, ParameterSetName = 'Reset')][switch]$Reset
    )
    if ($Reset) { $script:TTConfigPath = $null }
    else {
        if (-not (Test-Path -LiteralPath $Path)) { throw "Fichier introuvable : $Path" }
        $null = Import-PowerShellDataFile -Path $Path    # validation de la syntaxe
        $script:TTConfigPath = (Resolve-Path -LiteralPath $Path).Path
    }
    $script:TTConfig = $null
    $script:TTPdc = $null
    $null = Get-TTConfig
    Write-Host "Configuration active : $(Get-TTConfig -Source)" -ForegroundColor Cyan
}

function New-TTConfigFile {
    <#
    .SYNOPSIS
        Copie la configuration par défaut à l'emplacement de l'organisation, pour la personnaliser.
    .EXAMPLE
        New-TTConfigFile                       # %ProgramData%\TechToolbox\TechToolbox.config.psd1
    .EXAMPLE
        New-TTConfigFile -Path C:\Temp\ClientA.psd1 -Open
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path = (Join-Path $env:ProgramData 'TechToolbox\TechToolbox.config.psd1'), [switch]$Force, [switch]$Open)
    if ((Test-Path -LiteralPath $Path) -and -not $Force) { throw "$Path existe déjà (utilisez -Force pour l'écraser)." }
    if ($PSCmdlet.ShouldProcess($Path, 'Créer le fichier de configuration')) {
        New-Item -Path (Split-Path $Path) -ItemType Directory -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $script:TTModuleRoot 'Config\TechToolbox.config.psd1') -Destination $Path -Force
        Write-TTLog -Level Action -Message "Fichier de configuration créé : $Path"
        if ($Open) { notepad.exe $Path }
        Get-Item -LiteralPath $Path
    }
}

function Get-TTLog {
    <#
    .SYNOPSIS
        Lit le journal des actions (qui a fait quoi, quand, sur quelle cible).
    .EXAMPLE
        Get-TTLog -Days 7 -Level Action | Out-GridView
    .EXAMPLE
        Get-TTLog -Target julie.bernard
    #>
    [CmdletBinding()]
    param([int]$Days = 30, [ValidateSet('Info', 'Warning', 'Error', 'Action')][string[]]$Level, [string]$Target, [string]$User)
    $dir = Expand-TTPath -Path (Get-TTConfig).LogPath
    if (-not (Test-Path -LiteralPath $dir)) { return }
    $since = (Get-Date).AddDays(-$Days)
    $header = 'Date', 'Niveau', 'Technicien', 'Poste', 'Fonction', 'Cible', 'Message'
    Get-ChildItem -LiteralPath $dir -Filter 'TechToolbox_*.log' |
        Where-Object LastWriteTime -ge $since.AddMonths(-1) |
        ForEach-Object { Import-Csv -LiteralPath $_.FullName -Delimiter ';' -Header $header -Encoding UTF8 } |
        Where-Object {
            ([datetime]$_.Date -ge $since) -and
            (-not $Level -or $Level -contains $_.Niveau) -and
            (-not $Target -or $_.Cible -like "*$Target*") -and
            (-not $User -or $_.Technicien -like "*$User*")
        }
}
