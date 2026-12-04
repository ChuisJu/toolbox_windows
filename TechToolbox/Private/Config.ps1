function Merge-TTHashtable {
    # Fusion récursive : les clés de $Override remplacent celles de $Base
    param([hashtable]$Base, [hashtable]$Override)
    $result = @{}
    foreach ($k in $Base.Keys) { $result[$k] = $Base[$k] }
    foreach ($k in $Override.Keys) {
        if ($result[$k] -is [hashtable] -and $Override[$k] -is [hashtable]) {
            $result[$k] = Merge-TTHashtable -Base $result[$k] -Override $Override[$k]
        } else {
            $result[$k] = $Override[$k]
        }
    }
    return $result
}

function Get-TTConfigCandidatePath {
    $paths = @()
    if ($env:TECHTOOLBOX_CONFIG) { $paths += $env:TECHTOOLBOX_CONFIG }
    if ($env:ProgramData) { $paths += (Join-Path $env:ProgramData 'TechToolbox\TechToolbox.config.psd1') }
    return $paths
}

function Expand-TTPath {
    param([string]$Path, [switch]$Create)
    $p = [Environment]::ExpandEnvironmentVariables($Path)
    if ($Create -and -not (Test-Path -LiteralPath $p)) {
        New-Item -Path $p -ItemType Directory -Force | Out-Null
    }
    return $p
}

function Test-TTAdmin {
    try {
        $id = [Security.Principal.WindowsIdentity]::GetCurrent()
        return (New-Object Security.Principal.WindowsPrincipal $id).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $false }
}

function Test-TTLocalComputer {
    param([string]$ComputerName)
    if ([string]::IsNullOrWhiteSpace($ComputerName)) { return $true }
    $local = @('.', 'localhost', '127.0.0.1', '::1', $env:COMPUTERNAME)
    if ($env:USERDNSDOMAIN) { $local += "$env:COMPUTERNAME.$env:USERDNSDOMAIN" }
    return ($local -contains $ComputerName)
}
