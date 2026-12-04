function New-TTUser {
    <#
    .SYNOPSIS
        Crée un compte selon les règles de l'organisation (login, OU, UPN, groupes, mot de passe).
    .DESCRIPTION
        - Login généré selon AD.LoginFormat, sans accent, unique (suffixe 2, 3... si déjà pris)
        - Nom (CN) rendu unique dans l'OU en cas d'homonyme
        - Groupes : AD.DefaultGroups + AD.DepartmentGroups[Service] + groupes d'un compte modèle
        - Mot de passe généré si non fourni, changement imposé à la première connexion
        Renvoie le compte créé et le mot de passe temporaire.
    .EXAMPLE
        New-TTUser -Prenom 'Hélène' -Nom "D'Arc" -Service RH -Fonction 'Chargée de recrutement' -WhatIf
    .EXAMPLE
        New-TTUser -Prenom Léa -Nom Garnier -Service Comptabilite -Modele paul.martin -Manager marie.dupont
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Prenom,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Nom,
        [Parameter(ValueFromPipelineByPropertyName)][string]$Service,
        [Parameter(ValueFromPipelineByPropertyName)][string]$Fonction,
        [Parameter(ValueFromPipelineByPropertyName)][string]$Telephone,
        [Parameter(ValueFromPipelineByPropertyName)][string]$Manager,
        [Parameter(ValueFromPipelineByPropertyName)][Alias('CopyGroupsFrom')][string]$Modele,
        [string]$Path,
        [securestring]$Password,
        [switch]$Disabled
    )
    begin {
        Assert-TTADModule
        $ad = (Get-TTConfig).AD
        $dom = Get-ADDomain
        $pdc = Get-TTPdc
        $suffix = if ($ad.UpnSuffix) { $ad.UpnSuffix } else { $dom.DNSRoot }
    }
    process {
        $Prenom = $Prenom.Trim(); $Nom = $Nom.Trim()
        $ou = if ($Path) { Resolve-TTOU $Path } else { Resolve-TTOU $ad.UserOU }

        # Login unique
        $base = ConvertTo-TTLogin -Prenom $Prenom -Nom $Nom
        if (-not $base) { Write-TTLog -Level Error -Message "Login vide pour '$Prenom $Nom'"; return }
        $login = $base; $i = 1
        while (Get-ADUser -Filter "SamAccountName -eq '$login'" -Server $pdc) {
            $i++
            $max = [int]$ad.LoginMaxLength - "$i".Length
            $login = ($(if ($base.Length -gt $max) { $base.Substring(0, $max) } else { $base })) + $i
        }
        # Nom (CN) unique dans l'OU
        $display = Format-TTDisplayName -Prenom $Prenom -Nom $Nom
        $cn = $display
        if (Get-ADUser -Filter "Name -eq '$($cn -replace "'", "''")'" -SearchBase $ou -SearchScope OneLevel -Server $pdc) { $cn = "$display ($login)" }

        $plain = $null
        if (-not $Password) { $plain = New-TTPassword; $Password = ConvertTo-SecureString $plain -AsPlainText -Force }

        $p = @{
            Name                  = $cn
            DisplayName           = $display
            GivenName             = $Prenom
            Surname               = $Nom
            SamAccountName        = $login
            UserPrincipalName     = "$login@$suffix"
            Path                  = $ou
            AccountPassword       = $Password
            ChangePasswordAtLogon = $true
            Enabled               = (-not $Disabled)
            Server                = $pdc
            ErrorAction           = 'Stop'
        }
        if ($Service)   { $p.Department = $Service }
        if ($Fonction)  { $p.Title = $Fonction }
        if ($Telephone) { $p.OfficePhone = $Telephone }
        if ($Manager)   { $p.Manager = (Get-ADUser $Manager -Server $pdc).DistinguishedName }

        if (-not $PSCmdlet.ShouldProcess("$login ($cn) dans $ou", 'Créer le compte')) {
            return [PSCustomObject]@{ Login = $login; Nom = $cn; UPN = $p.UserPrincipalName; OU = $ou; Groupes = ''; MotDePasse = ''; Resultat = 'Simulation' }
        }
        New-ADUser @p

        $groups = @($ad.DefaultGroups)
        if ($Service -and $ad.DepartmentGroups -and $ad.DepartmentGroups.ContainsKey($Service)) { $groups += $ad.DepartmentGroups[$Service] }
        if ($Modele) {
            $groups += Get-ADPrincipalGroupMembership -Identity $Modele -Server $pdc |
                Where-Object { $_.SID.Value -notlike '*-513' } | Select-Object -ExpandProperty SamAccountName
        }
        $groups = @($groups | Where-Object { $_ } | Sort-Object -Unique)
        $added = @()
        foreach ($g in $groups) {
            try { Add-ADGroupMember -Identity $g -Members $login -Server $pdc -ErrorAction Stop; $added += $g }
            catch { Write-TTLog -Level Warning -Target $login -Message "Groupe $g : $($_.Exception.Message)" }
        }
        Write-TTLog -Level Action -Target $login -Message "Compte créé dans $ou ; groupes : $($added -join ', ')"
        [PSCustomObject]@{ Login = $login; Nom = $cn; UPN = $p.UserPrincipalName; OU = $ou; Groupes = $added -join ', '; MotDePasse = $plain; Resultat = 'Créé' }
    }
}

function Import-TTUser {
    <#
    .SYNOPSIS
        Création en masse depuis un CSV, avec correspondance de colonnes configurable et rapport.
    .DESCRIPTION
        Colonnes reconnues via Import.ColumnMap : Prenom, Nom, Service, Fonction, Telephone, Manager, Modele.
        Chaque ligne est traitée indépendamment : une erreur n'arrête pas l'import.
        Le rapport (CSV) est écrit dans le dossier des rapports. Les mots de passe n'y figurent
        qu'avec -IncludePassword (fichier à transmettre puis supprimer).
    .EXAMPLE
        Import-TTUser -Path C:\TP\nouveaux_arrivants.csv -WhatIf
    .EXAMPLE
        Import-TTUser -Path .\arrivees.csv -Encoding Default -IncludePassword
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$Path,
        [string]$Delimiter,
        [ValidateSet('UTF8', 'Default', 'Unicode', 'UTF7', 'UTF32', 'ASCII', 'BigEndianUnicode', 'OEM')][string]$Encoding,
        [switch]$IncludePassword
    )
    Assert-TTADModule
    $cfg = Get-TTConfig
    if (-not $Delimiter) { $Delimiter = $cfg.Import.Delimiter }
    if (-not $Encoding)  { $Encoding = $cfg.Import.Encoding }
    $rows = @(Import-Csv -LiteralPath $Path -Delimiter $Delimiter -Encoding $Encoding)
    if ($rows.Count -eq 0) { throw "Aucune ligne lue dans $Path (séparateur '$Delimiter' ?)" }
    $map = $cfg.Import.ColumnMap
    $cols = $rows[0].PSObject.Properties.Name
    foreach ($req in 'Prenom', 'Nom') {
        if ($cols -notcontains $map[$req]) { throw "Colonne '$($map[$req])' absente du CSV (colonnes lues : $($cols -join ', '))" }
    }
    if (($rows | Select-Object -First 5 | Out-String) -match 'Ã|Â') { Write-Warning "Accents mal lus : relancez avec -Encoding $(if ($Encoding -eq 'UTF8') { 'Default' } else { 'UTF8' })" }

    $n = 0
    $results = foreach ($r in $rows) {
        $n++
        Write-Progress -Activity 'Import des comptes' -Status "$n / $($rows.Count)" -PercentComplete ($n / $rows.Count * 100)
        $p = @{}
        foreach ($k in $map.Keys) {
            $col = $map[$k]
            if ($cols -contains $col -and $r.$col) { $p[$k] = $r.$col.Trim() }
        }
        if (-not $p.Prenom -or -not $p.Nom) {
            [PSCustomObject]@{ Ligne = $n; Login = ''; Nom = ''; Groupes = ''; MotDePasse = ''; Resultat = 'Ignorée : prénom ou nom vide' }
            continue
        }
        try {
            New-TTUser @p -WhatIf:$WhatIfPreference -ErrorAction Stop |
                Select-Object @{ n = 'Ligne'; e = { $n } }, Login, Nom, Groupes, MotDePasse, Resultat
        } catch {
            Write-TTLog -Level Error -Message "Ligne $n ($($p.Prenom) $($p.Nom)) : $($_.Exception.Message)"
            [PSCustomObject]@{ Ligne = $n; Login = ''; Nom = "$($p.Prenom) $($p.Nom)"; Groupes = ''; MotDePasse = ''; Resultat = "Erreur : $($_.Exception.Message)" }
        }
    }
    Write-Progress -Activity 'Import des comptes' -Completed
    if (-not $IncludePassword) { $results = $results | Select-Object * -ExcludeProperty MotDePasse }
    $dir = Expand-TTPath -Path $cfg.ReportPath -Create
    $report = Join-Path $dir ('Import_{0}.csv' -f (Get-Date -Format 'yyyyMMdd_HHmm'))
    $results | Export-Csv -LiteralPath $report -NoTypeInformation -Delimiter ';' -Encoding UTF8
    Write-TTLog -Level Action -Message "Import $Path : $(@($results | Where-Object Resultat -eq 'Créé').Count) créé(s) sur $($rows.Count) ; rapport $report"
    $results
    Write-Host "Rapport : $report" -ForegroundColor Cyan
    if ($IncludePassword) { Write-Warning 'Le rapport contient des mots de passe : transmettez-le de façon sécurisée puis supprimez-le.' }
}

function Disable-TTUser {
    <#
    .SYNOPSIS
        Procédure de départ complète et réversible.
    .DESCRIPTION
        1. Sauvegarde JSON (groupes, OU, responsable, description) dans ReportPath\Departs
        2. Description horodatée (date, technicien, motif)
        3. Désactivation + mot de passe aléatoire (coupe les accès mémorisés)
        4. Retrait des groupes (sauf groupe principal)
        5. Déplacement dans l'OU des comptes désactivés
        Chaque étape est paramétrable dans AD.Departure. Restore-TTUser annule l'opération.
    .EXAMPLE
        Disable-TTUser lucas.petit -Reason 'Fin de contrat' -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('SamAccountName', 'Login')][string[]]$Identity,
        [string]$Reason = 'Départ'
    )
    begin {
        Assert-TTADModule
        $cfg = Get-TTConfig
        $dep = $cfg.AD.Departure
        $pdc = Get-TTPdc
        $bdir = Join-Path (Expand-TTPath -Path $cfg.ReportPath -Create) $dep.BackupFolder
        New-Item -Path $bdir -ItemType Directory -Force | Out-Null
    }
    process {
        foreach ($id in $Identity) {
            $u = Get-ADUser -Identity $id -Server $pdc -Properties MemberOf, Description, Manager, Department, Title -ErrorAction Stop
            if (-not $PSCmdlet.ShouldProcess($u.SamAccountName, "Procédure de départ ($Reason)")) { continue }
            $stamp = Get-Date -Format 'yyyyMMdd_HHmm'
            $backup = [ordered]@{
                Login       = $u.SamAccountName
                Date        = (Get-Date).ToString('s')
                Technicien  = "$env:USERDOMAIN\$env:USERNAME"
                Motif       = $Reason
                OU          = ($u.DistinguishedName -replace '^CN=(?:[^,\\]|\\.)+,', '')
                Description = $u.Description
                Manager     = $u.Manager
                Groupes     = @($u.MemberOf)
            }
            $file = Join-Path $bdir ('{0}_{1}.json' -f $u.SamAccountName, $stamp)
            $backup | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $file -Encoding UTF8
            $steps = @('Sauvegarde')

            Set-ADUser $u -Server $pdc -Description ("Désactivé le {0} par {1} - {2}" -f (Get-Date -Format 'dd/MM/yyyy'), $env:USERNAME, $Reason)
            Disable-ADAccount $u -Server $pdc; $steps += 'Désactivé'
            if ($dep.ScramblePassword) {
                Set-ADAccountPassword $u -Server $pdc -Reset -NewPassword (New-TTPassword -Length 32 -AsSecureString); $steps += 'Mot de passe brouillé'
            }
            if ($dep.RemoveGroups -and $u.MemberOf) {
                foreach ($g in $u.MemberOf) {
                    try { Remove-ADGroupMember -Identity $g -Members $u -Server $pdc -Confirm:$false -ErrorAction Stop }
                    catch { Write-TTLog -Level Warning -Target $u.SamAccountName -Message "Retrait de $g : $($_.Exception.Message)" }
                }
                $steps += "$($u.MemberOf.Count) groupe(s) retiré(s)"
            }
            if ($dep.MoveToDisabledOU) {
                $target = Resolve-TTOU $cfg.AD.DisabledUserOU
                if ($u.DistinguishedName -notlike "*,$target") { Move-ADObject -Identity $u.DistinguishedName -TargetPath $target -Server $pdc; $steps += 'Déplacé' }
            }
            Write-TTLog -Level Action -Target $u.SamAccountName -Message "Départ ($Reason) : $($steps -join ', ') ; sauvegarde $file"
            [PSCustomObject]@{ Login = $u.SamAccountName; Etapes = $steps -join ', '; Sauvegarde = $file }
        }
    }
}

function Restore-TTUser {
    <#
    .SYNOPSIS
        Annule une procédure de départ à partir de sa sauvegarde JSON (retour d'un collaborateur).
    .EXAMPLE
        Restore-TTUser lucas.petit            # dernière sauvegarde du compte
    .EXAMPLE
        Restore-TTUser -BackupFile '...\Departs\lucas.petit_20261204_1012.json' -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Login')]
    param(
        [Parameter(Mandatory, Position = 0, ParameterSetName = 'Login')][string]$Identity,
        [Parameter(Mandatory, ParameterSetName = 'File')][string]$BackupFile
    )
    Assert-TTADModule
    $cfg = Get-TTConfig
    $pdc = Get-TTPdc
    if (-not $BackupFile) {
        $bdir = Join-Path (Expand-TTPath -Path $cfg.ReportPath) $cfg.AD.Departure.BackupFolder
        $BackupFile = Get-ChildItem -LiteralPath $bdir -Filter "$Identity`_*.json" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
        if (-not $BackupFile) { throw "Aucune sauvegarde de départ pour $Identity dans $bdir" }
    }
    $b = Get-Content -LiteralPath $BackupFile -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not $PSCmdlet.ShouldProcess($b.Login, "Restaurer depuis $BackupFile")) { return }
    $u = Get-ADUser -Identity $b.Login -Server $pdc
    if ($u.DistinguishedName -notlike "*,$($b.OU)") { Move-ADObject -Identity $u.DistinguishedName -TargetPath $b.OU -Server $pdc }
    $restored = 0
    foreach ($g in $b.Groupes) {
        try { Add-ADGroupMember -Identity $g -Members $b.Login -Server $pdc -ErrorAction Stop; $restored++ }
        catch { Write-TTLog -Level Warning -Target $b.Login -Message "Groupe $g : $($_.Exception.Message)" }
    }
    if ($b.Description) { Set-ADUser -Identity $b.Login -Server $pdc -Description $b.Description }
    else { Set-ADUser -Identity $b.Login -Server $pdc -Clear description }
    Enable-ADAccount -Identity $b.Login -Server $pdc
    Write-TTLog -Level Action -Target $b.Login -Message "Compte restauré depuis $BackupFile ($restored groupe(s))"
    Write-Warning "Compte réactivé : réinitialisez son mot de passe (Reset-TTUserPassword $($b.Login))."
    [PSCustomObject]@{ Login = $b.Login; OU = $b.OU; GroupesRestaures = $restored; Sauvegarde = $BackupFile }
}

function Copy-TTUserGroup {
    <#
    .SYNOPSIS
        « Mêmes droits que » : copie les groupes d'un compte vers un autre (ajout ou miroir).
    .DESCRIPTION
        -Mode Add    : ajoute les groupes manquants (défaut)
        -Mode Mirror : ajoute les manquants ET retire ceux que le modèle n'a pas
        Le groupe principal (Utilisateurs du domaine) est toujours ignoré.
    .EXAMPLE
        Copy-TTUserGroup -Source paul.martin -Target marie.dupont -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$Target,
        [ValidateSet('Add', 'Mirror')][string]$Mode = 'Add'
    )
    Assert-TTADModule
    $pdc = Get-TTPdc
    $get = { param($u) @(Get-ADPrincipalGroupMembership -Identity $u -Server $pdc | Where-Object { $_.SID.Value -notlike '*-513' }) }
    $src = & $get $Source
    $dst = & $get $Target
    $toAdd = @($src | Where-Object { $dst.SID -notcontains $_.SID })
    $toRemove = if ($Mode -eq 'Mirror') { @($dst | Where-Object { $src.SID -notcontains $_.SID }) } else { @() }
    foreach ($g in $toAdd) {
        if ($PSCmdlet.ShouldProcess($Target, "Ajouter à $($g.Name)")) {
            Add-ADGroupMember -Identity $g -Members $Target -Server $pdc
            [PSCustomObject]@{ Groupe = $g.Name; Action = 'Ajouté' }
        }
    }
    foreach ($g in $toRemove) {
        if ($PSCmdlet.ShouldProcess($Target, "Retirer de $($g.Name)")) {
            Remove-ADGroupMember -Identity $g -Members $Target -Server $pdc -Confirm:$false
            [PSCustomObject]@{ Groupe = $g.Name; Action = 'Retiré' }
        }
    }
    if (-not $WhatIfPreference) { Write-TTLog -Level Action -Target $Target -Message "Groupes copiés depuis $Source ($Mode) : +$($toAdd.Count) / -$($toRemove.Count)" }
    Write-Host "L'utilisateur doit fermer et rouvrir sa session pour obtenir les nouveaux droits." -ForegroundColor Yellow
}
