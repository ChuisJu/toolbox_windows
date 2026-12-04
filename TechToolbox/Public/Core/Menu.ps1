function Read-TTComputer {
    $v = Read-Host 'Poste(s), séparés par des virgules [Entrée = ce poste]'
    if ([string]::IsNullOrWhiteSpace($v)) { return @($env:COMPUTERNAME) }
    return @($v -split '[,; ]+' | Where-Object { $_ })
}
function Read-TTValue {
    param([string]$Prompt, [string]$Default, [switch]$Mandatory)
    do {
        $label = if ($Default) { "$Prompt [$Default]" } else { $Prompt }
        $v = Read-Host $label
        if ([string]::IsNullOrWhiteSpace($v)) { $v = $Default }
    } while ($Mandatory -and [string]::IsNullOrWhiteSpace($v))
    return $v
}
function Read-TTYesNo {
    param([string]$Prompt)
    return ((Read-Host "$Prompt (o/N)") -match '^(o|oui|y|yes)$')
}

function Start-TechToolbox {
    <#
    .SYNOPSIS
        Menu interactif de la boîte à outils (alias : tt).
    .DESCRIPTION
        Toutes les fonctions du module, accessibles sans connaître leur syntaxe.
        H : aide ; ?n : aide de l'action n ; R : recettes de dépannage ;
        G : dernier résultat dans une grille ; E : export CSV ; L : journal ; C : configuration.
    .EXAMPLE
        Start-TechToolbox
    .EXAMPLE
        Start-TechToolbox -ConfigPath \\srv\it$\TechToolbox\ClientA.psd1
    #>
    [CmdletBinding()]
    param([string]$ConfigPath)
    if ($ConfigPath) { Set-TTConfig -Path $ConfigPath }
    $cfg = Get-TTConfig
    $transcript = $false
    if ($cfg.UseTranscript) {
        try {
            $tdir = Join-Path (Expand-TTPath -Path $cfg.LogPath -Create) 'Transcripts'
            New-Item -Path $tdir -ItemType Directory -Force | Out-Null
            Start-Transcript -Path (Join-Path $tdir ("{0}_{1}.txt" -f $env:USERNAME, (Get-Date -Format 'yyyyMMdd_HHmmss'))) -ErrorAction Stop | Out-Null
            $transcript = $true
        } catch { Write-Verbose "Transcript impossible : $($_.Exception.Message)" }
    }
    $hasAD = switch ($cfg.Menu.ShowAD) {
        'Always' { $true }
        'Never'  { $false }
        default  { [bool](Get-Module ActiveDirectory -ListAvailable) }
    }
    $isAdmin = Test-TTAdmin
    Write-TTLog -Level Info -Message 'Ouverture du menu'

    $A = {
        param($Key, $Cat, $Label, $Run, [string]$Format = 'Table', [bool]$AD = $false)
        [PSCustomObject]@{ Key = $Key; Cat = $Cat; Label = $Label; Run = $Run; Format = $Format; AD = $AD }
    }
    $actions = @(
        & $A '1'  'POSTE' 'Fiche du poste (local ou distant)'      { Get-TTComputerReport -ComputerName (Read-TTComputer) } 'List'
        & $A '2'  'POSTE' 'Espace disque'                          { Get-TTDiskSpace -ComputerName (Read-TTComputer) }
        & $A '3'  'POSTE' 'Logiciels installés'                    { $c = Read-TTComputer; Get-TTInstalledSoftware -ComputerName $c -Name ('*{0}*' -f (Read-TTValue 'Filtre sur le nom' '')) | Select-Object ComputerName, Nom, Version, Editeur, InstalleLe }
        & $A '4'  'POSTE' 'Historique des redémarrages'            { $c = Read-TTComputer; Get-TTRestartHistory -ComputerName $c -Days ([int](Read-TTValue 'Nombre de jours' '14')) }
        & $A '5'  'POSTE' 'Plantages d''applications'             { $c = Read-TTComputer; Get-TTAppCrash -ComputerName $c -Days ([int](Read-TTValue 'Nombre de jours' '7')) }
        & $A '6'  'POSTE' 'Redémarrage en attente ?'               { Test-TTPendingReboot -ComputerName (Read-TTComputer) }
        & $A '7'  'POSTE' 'Administrateurs locaux'                 { Get-TTLocalAdmin -ComputerName (Read-TTComputer) }
        & $A '8'  'POSTE' 'Sessions ouvertes'                      { Get-TTLoggedOnUser -ComputerName (Read-TTComputer) }
        & $A '9'  'POSTE' 'Profils utilisateurs'                   { Get-TTUserProfile -ComputerName (Read-TTComputer) }

        & $A '50' 'POSTE' 'Performances (CPU, RAM, disque)'        { Get-TTPerformance -ComputerName (Read-TTComputer) } 'List'
        & $A '51' 'POSTE' 'Programmes au démarrage'                { Get-TTStartupItem -ComputerName (Read-TTComputer) }
        & $A '52' 'POSTE' 'État Windows Update'                    { Get-TTUpdateStatus -ComputerName (Read-TTComputer) } 'List'
        & $A '53' 'POSTE' 'Usure de la batterie'                   { Get-TTBatteryHealth -ComputerName (Read-TTComputer) }
        & $A '54' 'POSTE' 'Certificats qui expirent'               { $c = Read-TTComputer; Get-TTCertificate -ComputerName $c -Days ([int](Read-TTValue 'Dans les N jours' '30')) }
        & $A '55' 'POSTE' 'État des imprimantes'                   { Get-TTPrinterStatus -ComputerName (Read-TTComputer) }
        & $A '56' 'POSTE' 'Connexion Wi-Fi'                        { Get-TTWifiInfo -ComputerName (Read-TTComputer) } 'List'
        & $A '57' 'POSTE' 'Lecteurs réseau des utilisateurs'       { Get-TTMappedDrive -ComputerName (Read-TTComputer) }
        & $A '58' 'POSTE' 'Rechercher dans les journaux'           {
            $c = Read-TTComputer; $k = Read-TTValue 'Mot à chercher (vide = toutes les erreurs)' ''; $h = [int](Read-TTValue 'Heures' '24')
            if ($k) { Search-TTEvent -ComputerName $c -Keyword $k -Hours $h } else { Search-TTEvent -ComputerName $c -Level Critical, Error -Hours $h }
        }

        & $A '10' 'DÉPANNAGE' 'Diagnostic réseau (ce poste)'       { Test-TTNetwork }
        & $A '11' 'DÉPANNAGE' 'Réparer le réseau (ce poste)'       { Repair-TTNetwork -Level (Read-TTValue 'Niveau Light ou Full' 'Light') }
        & $A '12' 'DÉPANNAGE' 'Débloquer l''impression'           { Repair-TTPrintSpooler -ComputerName (Read-TTComputer) -Confirm:$false }
        & $A '13' 'DÉPANNAGE' 'Nettoyer les fichiers temporaires'  {
            $c = Read-TTComputer
            Clear-TTTempFile -ComputerName $c -WhatIf | Out-Host
            if (Read-TTYesNo 'Supprimer ces fichiers') { Clear-TTTempFile -ComputerName $c -IncludeRecycleBin:(Read-TTYesNo 'Vider aussi la corbeille') -Confirm:$false }
        }
        & $A '14' 'DÉPANNAGE' 'Réinitialiser Windows Update'       { Reset-TTWindowsUpdate -ComputerName (Read-TTComputer) }
        & $A '15' 'DÉPANNAGE' 'Envoyer un message à l''utilisateur' { Send-TTUserMessage -ComputerName (Read-TTComputer) -Message (Read-TTValue 'Message' -Mandatory) -Confirm:$false }
        & $A '16' 'DÉPANNAGE' 'Redémarrer un poste (avec préavis)' { Restart-TTComputer -ComputerName (Read-TTComputer) -DelayMinutes ([int](Read-TTValue 'Délai en minutes' '5')) }
        & $A '17' 'DÉPANNAGE' 'Annuler un redémarrage programmé'   { Stop-TTRestart -ComputerName (Read-TTComputer) }
        & $A '18' 'DÉPANNAGE' 'Inventaire de parc (fichier ou OU)' {
            $src = Read-TTValue 'Fichier de postes (.txt) ou OU (OU=...)' -Mandatory
            if ($src -match '^(OU|CN)=') { Invoke-TTFleetReport -SearchBase $src } else { Invoke-TTFleetReport -Path $src }
        } 'List'
        & $A '19' 'DÉPANNAGE' 'Vider le cache Teams/Outlook/Edge'  {
            $c = Read-TTComputer; $u = Read-TTValue 'Login de l''utilisateur' -Mandatory
            $apps = @((Read-TTValue 'Applications (Teams, Outlook, Edge, Chrome)' 'Teams') -split '[,; ]+' | Where-Object { $_ })
            Clear-TTAppCache -App $apps -UserName $u -ComputerName $c -WhatIf | Out-Host
            if (Read-TTYesNo 'Fermer l''application et vider le cache') { Clear-TTAppCache -App $apps -UserName $u -ComputerName $c -RebuildOst:($apps -contains 'Outlook' -and (Read-TTYesNo 'Reconstruire aussi le fichier OST')) -Confirm:$false }
        }
        & $A '60' 'DÉPANNAGE' 'Redémarrer un service'              { $c = Read-TTComputer; Restart-TTService -ComputerName $c -Name ((Read-TTValue 'Nom du service (ex. Spooler)' -Mandatory) -split '[,; ]+') -Confirm:$false }
        & $A '61' 'DÉPANNAGE' 'Resynchroniser l''heure'             { Sync-TTTime -ComputerName (Read-TTComputer) -Confirm:$false }
        & $A '62' 'DÉPANNAGE' 'Désinstaller un logiciel'           {
            $c = Read-TTComputer; $n = '*{0}*' -f (Read-TTValue 'Nom du logiciel' -Mandatory)
            Uninstall-TTSoftware -Name $n -ComputerName $c -WhatIf
            if (Read-TTYesNo 'Désinstaller') { Uninstall-TTSoftware -Name $n -ComputerName $c -Confirm:$false }
        }
        & $A '70' 'À DISTANCE' 'Ouvrir RDP / Assistance / C$ / Gestion' { Connect-TTRemote (Read-TTValue 'Poste' -Mandatory) -Mode (Read-TTValue 'Rdp, Assistance, Explorer, Gestion, Journaux ou Services' 'Rdp') }
        & $A '71' 'À DISTANCE' 'Allumer un poste (Wake-on-LAN)'    { Send-TTWakeOnLan -MacAddress (Read-TTValue 'Adresse MAC' -Mandatory) }
        & $A '72' 'À DISTANCE' 'Copier des fichiers vers des postes' { Copy-TTFileToComputer -Path (Read-TTValue 'Fichier ou dossier source' -Mandatory) -Destination (Read-TTValue 'Dossier de destination' 'C:\Temp') -ComputerName (Read-TTComputer) -Confirm:$false }
        & $A '73' 'À DISTANCE' 'Exécuter un script sur des postes' { $f = Read-TTValue 'Chemin du script .ps1' -Mandatory; Invoke-TTScript -Path $f -ComputerName (Read-TTComputer) -Report }
        & $A '74' 'À DISTANCE' 'Compatibilité des postes (Windows, PowerShell)' { Test-TTCompatibility -ComputerName (Read-TTComputer) }
        & $A '75' 'À DISTANCE' 'Contrôle du poste du technicien' { Test-TTCompatibility -Self }
        & $A '40' 'GPO ET OFFICE' 'Forcer les stratégies de groupe'   { Invoke-TTGpUpdate -ComputerName (Read-TTComputer) -Confirm:$false }
        & $A '41' 'GPO ET OFFICE' 'GPO appliquées / refusées'         { $c = Read-TTComputer; $u = Read-TTValue 'Utilisateur DOMAINE\login (vide = partie ordinateur)' ''; Get-TTGpResult -ComputerName $c[0] -UserName $u -IncludeEvents }
        & $A '42' 'GPO ET OFFICE' 'Réparer Office'                    { Repair-TTOffice -ComputerName (Read-TTComputer) -Type (Read-TTValue 'Type Quick ou Online' 'Quick') }
        & $A '43' 'GPO ET OFFICE' 'Réinitialiser OneDrive (session utilisateur)' { Reset-TTOneDrive }
        & $A '44' 'GPO ET OFFICE' 'Réinitialiser un profil corrompu'  { $c = Read-TTComputer; Reset-TTUserProfile -ComputerName $c[0] -UserName (Read-TTValue 'Login' -Mandatory) } 'List'

        & $A '20' 'ACTIVE DIRECTORY' 'Rechercher un utilisateur'       { Find-TTUser (Read-TTValue 'Nom, prénom, login, mail ou téléphone' -Mandatory) } 'Table' $true
        & $A '21' 'ACTIVE DIRECTORY' 'Fiche et diagnostic d''un compte' { Get-TTUser (Read-TTValue 'Login' -Mandatory) } 'List' $true
        & $A '22' 'ACTIVE DIRECTORY' 'Déverrouiller un compte'         { Unlock-TTUser (Read-TTValue 'Login' -Mandatory) } 'Table' $true
        & $A '23' 'ACTIVE DIRECTORY' 'Déverrouiller (choix dans la liste)' { Unlock-TTUser -All -Select } 'Table' $true
        & $A '24' 'ACTIVE DIRECTORY' 'Réinitialiser un mot de passe'   { Reset-TTUserPassword (Read-TTValue 'Login' -Mandatory) -ToClipboard:(Read-TTYesNo 'Copier dans le presse-papiers plutôt que l''afficher') -Confirm:$false } 'Table' $true
        & $A '25' 'ACTIVE DIRECTORY' 'Origine d''un verrouillage'       { Find-TTLockoutSource (Read-TTValue 'Login (vide = tous)' '') -Hours ([int](Read-TTValue 'Heures' '24')) } 'Table' $true
        & $A '26' 'ACTIVE DIRECTORY' 'Créer un utilisateur'            {
            $p = @{ Prenom = (Read-TTValue 'Prénom' -Mandatory); Nom = (Read-TTValue 'Nom' -Mandatory) }
            foreach ($k in 'Service', 'Fonction', 'Telephone', 'Manager', 'Modele') { $v = Read-TTValue "$k (facultatif)" ''; if ($v) { $p[$k] = $v } }
            New-TTUser @p -WhatIf | Out-Host
            if (Read-TTYesNo 'Créer ce compte') { New-TTUser @p -Confirm:$false }
        } 'List' $true
        & $A '27' 'ACTIVE DIRECTORY' 'Import CSV (simulation puis création)' {
            $f = Read-TTValue 'Chemin du CSV' -Mandatory
            Import-TTUser -Path $f -WhatIf | Format-Table -AutoSize | Out-Host
            if (Read-TTYesNo 'Lancer la création') { Import-TTUser -Path $f -IncludePassword:(Read-TTYesNo 'Inclure les mots de passe dans le rapport') -Confirm:$false }
        } 'Table' $true
        & $A '28' 'ACTIVE DIRECTORY' '« Mêmes droits que » (copie des groupes)' {
            $s = Read-TTValue 'Compte modèle' -Mandatory; $t = Read-TTValue 'Compte à compléter' -Mandatory
            Copy-TTUserGroup -Source $s -Target $t -WhatIf
            if (Read-TTYesNo 'Appliquer') { Copy-TTUserGroup -Source $s -Target $t -Confirm:$false }
        } 'Table' $true
        & $A '29' 'ACTIVE DIRECTORY' 'Départ d''un collaborateur'        { Disable-TTUser (Read-TTValue 'Login' -Mandatory) -Reason (Read-TTValue 'Motif' 'Départ') } 'List' $true
        & $A '30' 'ACTIVE DIRECTORY' 'Retour d''un collaborateur'        { Restore-TTUser (Read-TTValue 'Login' -Mandatory) } 'List' $true
        & $A '31' 'ACTIVE DIRECTORY' 'Mots de passe qui expirent'      { Get-TTPasswordExpiry -Days ([int](Read-TTValue 'Dans les N jours' "$($cfg.Thresholds.PasswordExpiryDays)")) } 'Table' $true
        & $A '32' 'ACTIVE DIRECTORY' 'Rapport de santé de l''annuaire'   { Get-TTADReport } 'Table' $true
        & $A '33' 'ACTIVE DIRECTORY' 'Mot de passe LAPS d''un poste'      { Get-TTLapsPassword (Read-TTValue 'Poste' -Mandatory) -ToClipboard:(Read-TTYesNo 'Copier dans le presse-papiers plutôt que l''afficher') } 'List' $true
        & $A '34' 'ACTIVE DIRECTORY' 'Clé de récupération BitLocker'     { Get-TTBitLockerKey (Read-TTValue 'Poste' -Mandatory) -KeyId (Read-TTValue 'Début de l''ID de clé (vide = toutes)' '') } 'List' $true
        & $A '35' 'ACTIVE DIRECTORY' 'Pourquoi pas accès à ce dossier ?' { Test-TTFolderAccess -Path (Read-TTValue 'Chemin (\\serveur\partage\dossier)' -Mandatory) -Identity (Read-TTValue 'Login' -Mandatory) } 'List' $true
        & $A '36' 'ACTIVE DIRECTORY' 'Membres d''un groupe'             { Get-TTGroupMember (Read-TTValue 'Groupe' -Mandatory) -Recursive } 'Table' $true
        & $A '37' 'ACTIVE DIRECTORY' 'Comparer les groupes de deux comptes' { Compare-TTUserGroup (Read-TTValue 'Premier login' -Mandatory) (Read-TTValue 'Second login' -Mandatory) -Recursive } 'Table' $true
        & $A '38' 'ACTIVE DIRECTORY' 'Trouver un poste (nom, description)' { Find-TTComputer (Read-TTValue 'Recherche' -Mandatory) -ResolveIP } 'Table' $true
        & $A '39' 'ACTIVE DIRECTORY' 'Versions de Windows du parc'     { Get-TTOSReport } 'Table' $true
        & $A '46' 'ACTIVE DIRECTORY' 'Groupes vides'                   { Get-TTEmptyGroup } 'Table' $true
    ) | Where-Object { $hasAD -or -not $_.AD }

    $last = $null
    do {
        Clear-Host
        Write-Host ('=' * 70) -ForegroundColor DarkCyan
        Write-Host (" {0}  -  {1}" -f $cfg.Menu.Title, $cfg.Organisation) -ForegroundColor Cyan
        Write-Host (" {0}\{1} sur {2}   Admin : {3}   AD : {4}" -f $env:USERDOMAIN, $env:USERNAME, $env:COMPUTERNAME,
            $(if ($isAdmin) { 'oui' } else { 'NON' }), $(if ($hasAD) { 'oui' } else { 'non' })) -ForegroundColor DarkGray
        Write-Host ('=' * 70) -ForegroundColor DarkCyan
        foreach ($cat in ($actions | Select-Object -ExpandProperty Cat -Unique)) {
            Write-Host "`n $cat" -ForegroundColor Yellow
            $items = @($actions | Where-Object Cat -eq $cat)
            for ($i = 0; $i -lt $items.Count; $i += 2) {
                $l = '  {0,3}. {1,-38}' -f $items[$i].Key, $items[$i].Label
                if ($i + 1 -lt $items.Count) { $l += '{0,3}. {1}' -f $items[$i + 1].Key, $items[$i + 1].Label }
                Write-Host $l
            }
        }
        Write-Host "`n   H. Aide   ?n. Aide de l'action n   R. Recettes de dépannage   G. Résultat en grille   E. Export CSV   L. Journal   C. Config   Q. Quitter" -ForegroundColor DarkCyan
        if (-not $isAdmin) { Write-Host '   (console non administrateur : certaines actions échoueront)' -ForegroundColor DarkYellow }
        $choice = (Read-Host "`nChoix").Trim().ToUpper()

        switch ($choice) {
            'Q' { break }
            'G' { if ($last) { $last | Show-TTGrid -Title 'TechToolbox - dernier résultat' } else { Write-Host 'Aucun résultat.' } ; Read-Host 'Entrée pour continuer' | Out-Null }
            'E' {
                if ($last) {
                    $f = Join-Path (Expand-TTPath -Path $cfg.ReportPath -Create) ('Export_{0}.csv' -f (Get-Date -Format 'yyyyMMdd_HHmmss'))
                    $last | Export-TTCsv -LiteralPath $f
                    Write-Host "Exporté : $f" -ForegroundColor Green
                } else { Write-Host 'Aucun résultat.' }
                Read-Host 'Entrée pour continuer' | Out-Null
            }
            'L' { Get-TTLog -Days 7 | Show-TTGrid -Title 'Journal TechToolbox (7 jours)'; Read-Host 'Entrée pour continuer' | Out-Null }
            'H' { Get-TTHelp | Out-Host; Read-Host 'Entrée pour continuer' | Out-Null }
            'R' { Get-TTHelp -Recipes | Out-Host; Read-Host 'Entrée pour continuer' | Out-Null }
            { $_ -match '^\?\s*(\d+)$' } {
                $null = $_ -match '(\d+)'
                $a = $actions | Where-Object Key -eq $Matches[1]
                $cmd = if ($a) { [regex]::Match($a.Run.ToString(), '\b[A-Z][a-z]+-TT\w+').Value }
                if ($cmd) { Get-Help $cmd -Detailed | Out-Host } else { Write-Host 'Action inconnue.' -ForegroundColor Red }
                Read-Host 'Entrée pour continuer' | Out-Null
                continue
            }
            'C' {
                Write-Host "Configuration active : $(Get-TTConfig -Source)" -ForegroundColor Cyan
                Write-Host "Journaux : $(Expand-TTPath $cfg.LogPath)`nRapports : $(Expand-TTPath $cfg.ReportPath)"
                Read-Host 'Entrée pour continuer' | Out-Null
            }
            default {
                $a = $actions | Where-Object Key -eq $choice
                if (-not $a) { Write-Host 'Choix inconnu.' -ForegroundColor Red; Start-Sleep -Seconds 1; continue }
                Write-Host "`n--- $($a.Label) ---`n" -ForegroundColor Cyan
                try {
                    $res = @(& $a.Run)
                    $objects = @($res | Where-Object { $_ -and $_.GetType().Name -notmatch 'Format|GroupInfo' })
                    if ($objects.Count) {
                        $last = $objects
                        if ($a.Format -eq 'List') { $objects | Format-List | Out-Host } else { $objects | Format-Table -AutoSize -Wrap | Out-Host }
                    } elseif (-not $res.Count) { Write-Host 'Aucun résultat.' -ForegroundColor DarkGray }
                } catch {
                    Write-TTLog -Level Error -Message "$($a.Label) : $($_.Exception.Message)"
                }
                Read-Host "`nEntrée pour revenir au menu" | Out-Null
            }
        }
    } while ($choice -ne 'Q')

    Write-TTLog -Level Info -Message 'Fermeture du menu'
    if ($transcript) { Stop-Transcript | Out-Null }
}
