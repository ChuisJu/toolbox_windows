function Get-TTStaleAccount {
    <#
    .SYNOPSIS
        Comptes utilisateurs ou ordinateurs actifs mais inutilisés depuis N jours (et jamais utilisés).
    .DESCRIPTION
        Un compte jamais connecté n'est retenu que s'il a été créé il y a plus de N jours.
        LastLogonDate est répliquée avec 9 à 14 jours de retard : fiable au-delà de 30 jours.
        -Disable désactive les comptes trouvés (avec -WhatIf / confirmation).
    .EXAMPLE
        Get-TTStaleAccount -Type User -Days 90
    .EXAMPLE
        Get-TTStaleAccount -Type Computer -Days 120 -Disable -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [ValidateSet('User', 'Computer')][string]$Type = 'User',
        [int]$Days,
        [string]$SearchBase,
        [switch]$Disable
    )
    Assert-TTADModule
    $ad = (Get-TTConfig).AD
    if (-not $Days) { $Days = [int]$ad.InactiveDays }
    $limit = (Get-Date).AddDays(-$Days)
    $p = @{ Filter = "Enabled -eq 'True'"; Properties = 'LastLogonDate', 'whenCreated', 'Description' }
    $sb = if ($SearchBase) { $SearchBase } else { $ad.SearchBase }
    if ($sb) { $p.SearchBase = Resolve-TTOU $sb }
    $objects = if ($Type -eq 'User') { Get-ADUser @p } else { $p.Properties += 'OperatingSystem'; Get-ADComputer @p }
    $exclude = @($ad.StaleExclude)
    $stale = $objects | Where-Object {
        $exclude -notcontains $_.SamAccountName -and
        (($_.LastLogonDate -and $_.LastLogonDate -lt $limit) -or (-not $_.LastLogonDate -and $_.whenCreated -lt $limit))
    } | ForEach-Object {
        [PSCustomObject]@{
            Type              = $Type
            Nom               = $_.Name
            Login             = $_.SamAccountName
            DerniereConnexion = $_.LastLogonDate
            JoursInactif      = if ($_.LastLogonDate) { [int]((Get-Date) - $_.LastLogonDate).TotalDays } else { 'Jamais' }
            CreeLe            = $_.whenCreated
            OS                = $_.OperatingSystem
            DN                = $_.DistinguishedName
        }
    } | Sort-Object DerniereConnexion
    if ($Disable) {
        foreach ($s in $stale) {
            if ($PSCmdlet.ShouldProcess($s.Login, 'Désactiver (inactif)')) {
                Disable-ADAccount -Identity $s.DN
                Set-ADObject -Identity $s.DN -Description ("Désactivé (inactif {0} j) le {1} par {2}" -f $s.JoursInactif, (Get-Date -Format 'dd/MM/yyyy'), $env:USERNAME)
                Write-TTLog -Level Action -Target $s.Login -Message "Compte inactif désactivé ($($s.JoursInactif) j)"
            }
        }
    }
    $stale
}

function Get-TTPasswordExpiry {
    <#
    .SYNOPSIS
        Comptes dont le mot de passe expire dans les N prochains jours (ou a déjà expiré).
    .EXAMPLE
        Get-TTPasswordExpiry -Days 14 | Export-Csv .\expiration.csv -NoTypeInformation -Delimiter ';' -Encoding UTF8
    #>
    [CmdletBinding()]
    param([int]$Days, [string]$SearchBase, [switch]$IncludeExpired)
    Assert-TTADModule
    $cfg = Get-TTConfig
    if (-not $Days) { $Days = [int]$cfg.Thresholds.PasswordExpiryDays }
    $p = @{ Filter = "Enabled -eq 'True' -and PasswordNeverExpires -eq 'False'"; Properties = 'msDS-UserPasswordExpiryTimeComputed', 'mail', 'PasswordLastSet' }
    $sb = if ($SearchBase) { $SearchBase } else { $cfg.AD.SearchBase }
    if ($sb) { $p.SearchBase = Resolve-TTOU $sb }
    $now = Get-Date; $limit = $now.AddDays($Days)
    Get-ADUser @p | ForEach-Object {
        $raw = $_.'msDS-UserPasswordExpiryTimeComputed'
        if ($raw -and $raw -gt 0 -and $raw -lt 9223372036854775807) {
            $exp = [datetime]::FromFileTime($raw)
            if ($exp -le $limit -and ($IncludeExpired -or $exp -ge $now)) {
                [PSCustomObject]@{
                    Nom         = $_.Name
                    Login       = $_.SamAccountName
                    Mail        = $_.mail
                    MdpChangeLe = $_.PasswordLastSet
                    ExpireLe    = $exp
                    JoursRestants = [math]::Floor(($exp - $now).TotalDays)
                }
            }
        }
    } | Sort-Object ExpireLe
}

function Get-TTADReport {
    <#
    .SYNOPSIS
        Rapport HTML de santé de l'annuaire : verrouillés, mots de passe qui expirent, inactifs, désactivés, ordinateurs obsolètes.
    .EXAMPLE
        Get-TTADReport
    .EXAMPLE
        Get-TTADReport -SearchBase 'OU=Agence Lyon' -NoOpen      # (à planifier chaque lundi)
    #>
    [CmdletBinding()]
    param([string]$SearchBase, [switch]$NoOpen)
    Assert-TTADModule
    $cfg = Get-TTConfig
    $pdc = Get-TTPdc
    $sbase = if ($SearchBase) { Resolve-TTOU $SearchBase } elseif ($cfg.AD.SearchBase) { Resolve-TTOU $cfg.AD.SearchBase } else { (Get-ADDomain).DistinguishedName }
    $policy = Get-ADDefaultDomainPasswordPolicy
    $sections = [ordered]@{
        'Comptes verrouillés'              = @(Search-ADAccount -LockedOut -UsersOnly -SearchBase $sbase -Server $pdc | Select-Object Name, SamAccountName, LastLogonDate)
        'Mots de passe expirant bientôt'   = @(Get-TTPasswordExpiry -SearchBase $sbase -IncludeExpired)
        "Utilisateurs inactifs ($($cfg.AD.InactiveDays) j)" = @(Get-TTStaleAccount -Type User -SearchBase $sbase | Select-Object Nom, Login, DerniereConnexion, JoursInactif, CreeLe)
        "Ordinateurs inactifs ($($cfg.AD.InactiveDays) j)"  = @(Get-TTStaleAccount -Type Computer -SearchBase $sbase | Select-Object Nom, OS, DerniereConnexion, JoursInactif)
        'Comptes désactivés'               = @(Search-ADAccount -AccountDisabled -UsersOnly -SearchBase $sbase | Select-Object Name, SamAccountName, DistinguishedName)
        'Mots de passe qui n''expirent jamais' = @(Get-ADUser -Filter "Enabled -eq 'True' -and PasswordNeverExpires -eq 'True'" -SearchBase $sbase | Select-Object Name, SamAccountName)
        'Stratégie de mot de passe'        = @([PSCustomObject]@{
            LongueurMin = $policy.MinPasswordLength; Complexite = $policy.ComplexityEnabled; DureeMaxJours = $policy.MaxPasswordAge.Days
            Historique = $policy.PasswordHistoryCount; SeuilVerrouillage = $policy.LockoutThreshold; DureeVerrouillage = $policy.LockoutDuration })
    }
    $html = Export-TTReport -Title "Santé de l'annuaire $((Get-ADDomain).DNSRoot)" -Sections $sections -BaseName 'Rapport_AD' -Open:(-not $NoOpen)
    $sections.Keys | ForEach-Object { [PSCustomObject]@{ Section = $_; Nombre = @($sections[$_]).Count } }
    Write-Host "Rapport : $html" -ForegroundColor Cyan
}
