function Test-TTFolderAccess {
    <#
    .SYNOPSIS
        « Pourquoi n'a-t-il pas accès à ce dossier ? » : droits NTFS et de partage d'un utilisateur, groupes imbriqués compris.
    .DESCRIPTION
        Croise les groupes de l'utilisateur (tokenGroups : groupes imbriqués inclus) avec :
          - les entrées NTFS du dossier (refus prioritaires),
          - les autorisations du partage si le chemin est en \\serveur\partage (WinRM vers le serveur).
        L'accès effectif retenu est le plus restrictif des deux. C'est une estimation :
        les groupes locaux du serveur de fichiers et les règles d'accès conditionnel ne sont pas évalués
        (onglet Sécurité > Avancé > Accès effectif pour une vérification exacte).
        Le technicien doit pouvoir lire les ACL du dossier.
    .EXAMPLE
        Test-TTFolderAccess -Path \\srv-fichiers\Compta\Clotures -Identity marie.dupont
    .EXAMPLE
        Test-TTFolderAccess -Path \\srv-fichiers\Compta -Identity marie.dupont -Detail
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Identity,
        [switch]$Detail,
        [pscredential]$Credential
    )
    Assert-TTADModule
    $u = Get-ADUser -Identity $Identity -Properties tokenGroups -ErrorAction Stop
    $sids = New-Object 'System.Collections.Generic.HashSet[string]'
    [void]$sids.Add($u.SID.Value)
    foreach ($g in $u.tokenGroups) { [void]$sids.Add("$g") }
    foreach ($w in 'S-1-1-0', 'S-1-5-11', 'S-1-5-2', 'S-1-5-32-545') { [void]$sids.Add($w) }   # Tout le monde, Utilisateurs authentifiés, Réseau, Utilisateurs
    $nameOf = { param($sid) try { ([Security.Principal.SecurityIdentifier]$sid).Translate([Security.Principal.NTAccount]).Value } catch { $sid } }

    # ---- NTFS
    $rows = New-Object System.Collections.Generic.List[object]
    $allow = [int64]0; $deny = [int64]0; $ntfsError = $null
    try {
        $acl = Get-Acl -LiteralPath $Path -ErrorAction Stop
        foreach ($r in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
            if ($r.PropagationFlags -band [Security.AccessControl.PropagationFlags]::InheritOnly) { continue }
            if (-not $sids.Contains($r.IdentityReference.Value)) { continue }
            $mask = ConvertTo-TTFileRight -Mask ([int64][int]$r.FileSystemRights)
            if ($r.AccessControlType -eq 'Deny') { $deny = $deny -bor $mask } else { $allow = $allow -bor $mask }
            $rows.Add([PSCustomObject]@{
                Niveau = 'NTFS'; Identite = (& $nameOf $r.IdentityReference.Value); Type = $(if ($r.AccessControlType -eq 'Deny') { 'Refus' } else { 'Autorisation' })
                Droits = (Get-TTRightsLabel -Mask $mask); Herite = $r.IsInherited
            })
        }
    } catch { $ntfsError = $_.Exception.Message }
    $effective = $allow -band (-bnot $deny)
    $ntfsLabel = if ($ntfsError) { "Inconnu ($ntfsError)" } else { Get-TTRightsLabel -Mask $effective }

    # ---- Partage
    $shareLabel = 'Sans objet (chemin local)'
    if ($Path -match '^\\\\([^\\]+)\\([^\\]+)') {
        $server = $Matches[1]; $share = $Matches[2]
        try {
            $p = @{ ComputerName = $server; ScriptBlock = { param($s) Get-SmbShareAccess -Name $s | Select-Object AccountName, AccessControlType, AccessRight }; ArgumentList = $share; ErrorAction = 'Stop' }
            if ($Credential) { $p.Credential = $Credential }
            $acc = @(Invoke-Command @p)
            $al = @(); $de = @()
            foreach ($a in $acc) {
                $sid = try { ([Security.Principal.NTAccount]$a.AccountName).Translate([Security.Principal.SecurityIdentifier]).Value } catch { $null }
                if (-not $sid -or -not $sids.Contains($sid)) { continue }
                if ("$($a.AccessControlType)" -eq 'Deny') { $de += "$($a.AccessRight)" } else { $al += "$($a.AccessRight)" }
                $rows.Add([PSCustomObject]@{ Niveau = 'Partage'; Identite = $a.AccountName; Type = $(if ("$($a.AccessControlType)" -eq 'Deny') { 'Refus' } else { 'Autorisation' }); Droits = "$($a.AccessRight)"; Herite = $false })
            }
            $shareLabel = Get-TTShareRightsLabel -AllowRights $al -DenyRights $de
        } catch { $shareLabel = "Inconnu (serveur $server injoignable en WinRM ou droits insuffisants)" }
    }

    Write-TTLog -Message "Contrôle d'accès à $Path" -Target $u.SamAccountName
    if ($Detail) { return $rows }

    $level = @{ 'Contrôle total' = 3; 'Modification' = 2; 'Lecture et exécution' = 1; 'Lecture' = 1; 'Aucun accès' = 0; 'Refusé' = 0 }
    $n = if ($level.ContainsKey($ntfsLabel)) { $level[$ntfsLabel] } elseif ($ntfsLabel -like 'Inconnu*') { $null } else { 1 }
    $s = if ($level.ContainsKey($shareLabel)) { $level[$shareLabel] } else { $null }
    $eff = if ($null -ne $n -and $null -ne $s) { [math]::Min($n, $s) } else { $n }
    $effLabel = switch ($eff) { 3 { 'Contrôle total' } 2 { 'Modification' } 1 { 'Lecture' } 0 { 'AUCUN ACCÈS' } default { 'Indéterminé' } }
    $why = @()
    if ($rows | Where-Object Type -eq 'Refus') { $why += 'Une entrée de REFUS s''applique (prioritaire sur les autorisations)' }
    if (-not ($rows | Where-Object { $_.Niveau -eq 'NTFS' -and $_.Type -eq 'Autorisation' }) -and -not $ntfsError) { $why += 'Aucun de ses groupes n''est autorisé en NTFS' }
    if ($s -eq 0) { $why += 'Aucun de ses groupes n''est autorisé sur le partage' }
    if ($eff -gt 0) { $why += 'Accès accordé : s''il échoue, faire fermer/rouvrir la session (groupes ajoutés récemment)' }

    [PSCustomObject]@{
        Utilisateur   = $u.SamAccountName
        Chemin        = $Path
        NTFS          = $ntfsLabel
        Partage       = $shareLabel
        AccesEffectif = $effLabel
        Explication   = $why -join ' | '
        Entrees       = ($rows | ForEach-Object { '{0} {1} {2} : {3}' -f $_.Niveau, $_.Type, $_.Identite, $_.Droits }) -join "`n"
    }
}
