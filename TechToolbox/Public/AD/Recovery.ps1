function Get-TTLapsPassword {
    <#
    .SYNOPSIS
        Mot de passe administrateur local géré par LAPS (Windows LAPS ou LAPS « historique »).
    .DESCRIPTION
        Windows LAPS (module LAPS, Windows 11 / Server 2019+ à jour) est utilisé s'il est présent,
        sinon l'attribut ms-Mcs-AdmPwd de l'ancien LAPS. Chaque consultation est journalisée,
        jamais le mot de passe lui-même. Nécessite la délégation de lecture LAPS sur l'OU.
    .EXAMPLE
        Get-TTLapsPassword PC07 -ToClipboard
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName,
        [switch]$ToClipboard
    )
    begin { Assert-TTADModule; $hasWinLaps = [bool](Get-Command Get-LapsADPassword -ErrorAction SilentlyContinue) }
    process {
        foreach ($c in $ComputerName) {
            $res = $null
            if ($hasWinLaps) {
                try {
                    $l = Get-LapsADPassword -Identity $c -AsPlainText -ErrorAction Stop
                    if ($l.Password) {
                        $res = [PSCustomObject]@{ ComputerName = $c; Compte = $l.Account; MotDePasse = $l.Password; ExpireLe = $l.ExpirationTimestamp; Source = 'Windows LAPS' }
                    }
                } catch { Write-Verbose "Windows LAPS : $($_.Exception.Message)" }
            }
            if (-not $res) {
                $o = Get-ADComputer -Identity $c -Properties 'ms-Mcs-AdmPwd', 'ms-Mcs-AdmPwdExpirationTime' -ErrorAction Stop
                if ($o.'ms-Mcs-AdmPwd') {
                    $exp = $o.'ms-Mcs-AdmPwdExpirationTime'
                    $res = [PSCustomObject]@{ ComputerName = $c; Compte = 'Administrateur local'; MotDePasse = $o.'ms-Mcs-AdmPwd'; ExpireLe = $(if ($exp) { [datetime]::FromFileTime([int64]$exp) }); Source = 'LAPS historique' }
                }
            }
            if (-not $res) {
                Write-TTLog -Level Warning -Target $c -Message "Aucun mot de passe LAPS lisible pour $c (LAPS non déployé, ou droits de lecture absents)"
                continue
            }
            Write-TTLog -Level Action -Target $c -Message "Consultation du mot de passe LAPS ($($res.Source))"
            if ($ToClipboard) {
                Set-Clipboard -Value $res.MotDePasse
                $res.MotDePasse = '(copié dans le presse-papiers)'
            }
            $res
        }
    }
}

function Get-TTBitLockerKey {
    <#
    .SYNOPSIS
        Clé de récupération BitLocker sauvegardée dans l'AD pour un poste.
    .DESCRIPTION
        -KeyId : les premiers caractères de l'identifiant affiché sur l'écran de récupération
        (« ID de clé de récupération »), pour retrouver la bonne clé quand il y en a plusieurs.
        Chaque consultation est journalisée. Nécessite le droit de lecture sur msFVE-RecoveryInformation.
    .EXAMPLE
        Get-TTBitLockerKey PC07
    .EXAMPLE
        Get-TTBitLockerKey PC07 -KeyId 4A1B2C3D
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string]$ComputerName,
        [string]$KeyId
    )
    Assert-TTADModule
    $pc = Get-ADComputer -Identity $ComputerName -ErrorAction Stop
    $keys = @(Get-ADObject -SearchBase $pc.DistinguishedName -SearchScope OneLevel -Filter "objectClass -eq 'msFVE-RecoveryInformation'" -Properties 'msFVE-RecoveryPassword', whenCreated)
    if ($KeyId) { $keys = @($keys | Where-Object { $_.Name -match ('\{' + [regex]::Escape($KeyId)) }) }
    if ($keys.Count -eq 0) {
        Write-TTLog -Level Warning -Target $ComputerName -Message "Aucune clé BitLocker dans l'AD pour $ComputerName$(if ($KeyId) { " (ID $KeyId)" }) : sauvegarde non configurée, ou droits absents"
        return
    }
    Write-TTLog -Level Action -Target $ComputerName -Message "Consultation de $($keys.Count) clé(s) BitLocker"
    $keys | Sort-Object whenCreated -Descending | ForEach-Object {
        [PSCustomObject]@{
            ComputerName = $ComputerName
            Date         = $_.whenCreated
            IdCle        = if ($_.Name -match '\{([0-9A-F\-]+)\}') { $Matches[1] } else { $_.Name }
            CleRecuperation = $_.'msFVE-RecoveryPassword'
        }
    }
}
