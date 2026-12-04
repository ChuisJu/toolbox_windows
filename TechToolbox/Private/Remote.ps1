function Invoke-TTCommand {
    <#
        Exécute un bloc en local ou à distance (WinRM), de façon transparente.
        Le bloc doit renvoyer des objets qui contiennent déjà ComputerName = $env:COMPUTERNAME.
        Les postes injoignables sont journalisés et signalés, sans arrêter le traitement.
    #>
    param(
        [string[]]$ComputerName = @($env:COMPUTERNAME),
        [Parameter(Mandatory)][scriptblock]$ScriptBlock,
        [object[]]$ArgumentList = @(),
        [pscredential]$Credential
    )
    $cfg = Get-TTConfig
    $ScriptBlock = Add-TTCompat -ScriptBlock $ScriptBlock     # versions de Windows / PowerShell
    $local  = @($ComputerName | Where-Object { Test-TTLocalComputer $_ })
    $remote = @($ComputerName | Where-Object { -not (Test-TTLocalComputer $_) } | Select-Object -Unique)

    if ($local.Count -gt 0) {
        & $ScriptBlock @ArgumentList
    }
    if ($remote.Count -eq 0) { return }

    if ($cfg.Remote.PingBeforeRun -and $remote.Count -gt 1) {
        $alive = @()
        foreach ($c in $remote) {
            if (Test-Connection -ComputerName $c -Count 1 -Quiet -ErrorAction SilentlyContinue) { $alive += $c }
            else { Write-TTLog -Level Warning -Target $c -Message "$c ne répond pas au ping : ignoré" }
        }
        $remote = $alive
        if ($remote.Count -eq 0) { return }
    }

    $p = @{
        ComputerName  = $remote
        ScriptBlock   = $ScriptBlock
        ArgumentList  = $ArgumentList
        ThrottleLimit = [int]$cfg.Remote.ThrottleLimit
        ErrorAction   = 'SilentlyContinue'
        ErrorVariable = 'remoteErrors'
    }
    if ($Credential) { $p.Credential = $Credential }
    Invoke-Command @p | Select-Object -Property * -ExcludeProperty PSComputerName, RunspaceId, PSShowComputerName

    foreach ($e in $remoteErrors) {
        $target = if ($e.TargetObject) { "$($e.TargetObject)" } else { "$($e.CategoryInfo.TargetName)" }
        Write-TTLog -Level Warning -Target $target -Message "Échec sur $target : $($e.Exception.Message)"
    }
}

function Assert-TTADModule {
    if (-not (Get-Module ActiveDirectory)) {
        if (Get-Module ActiveDirectory -ListAvailable) {
            Import-Module ActiveDirectory -ErrorAction Stop -Verbose:$false
        } else {
            throw "Module ActiveDirectory absent. Installez les RSAT : Add-WindowsCapability -Online -Name 'Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0'"
        }
    }
}

function Get-TTPdc {
    Assert-TTADModule
    if (-not $script:TTPdc) { $script:TTPdc = (Get-ADDomain).PDCEmulator }
    return $script:TTPdc
}

function Resolve-TTOU {
    # Complète une OU relative (OU=Utilisateurs) avec le DN du domaine
    param([string]$OU)
    if ([string]::IsNullOrWhiteSpace($OU)) { return (Get-ADDomain).DistinguishedName }
    if ($OU -match 'DC=') { return $OU }
    return '{0},{1}' -f $OU.TrimEnd(','), (Get-ADDomain).DistinguishedName
}
