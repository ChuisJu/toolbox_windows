# Catalogue des commandes par thème et recettes de dépannage.
# Sert à Get-TTHelp, au menu et à la génération de la documentation.

$script:TTCatalog = [ordered]@{
    'Poste : inventaire'          = @('Get-TTComputerReport', 'Get-TTDiskSpace', 'Get-TTInstalledSoftware', 'Get-TTBatteryHealth', 'Get-TTCertificate', 'Invoke-TTFleetReport')
    'Poste : diagnostic'          = @('Get-TTPerformance', 'Get-TTRestartHistory', 'Get-TTAppCrash', 'Search-TTEvent', 'Test-TTPendingReboot', 'Get-TTUpdateStatus', 'Get-TTStartupItem', 'Get-TTLoggedOnUser', 'Get-TTLocalAdmin')
    'Poste : réparation'          = @('Repair-TTPrintSpooler', 'Get-TTPrinterStatus', 'Restart-TTService', 'Clear-TTTempFile', 'Reset-TTWindowsUpdate', 'Sync-TTTime', 'Uninstall-TTSoftware', 'Restart-TTComputer', 'Stop-TTRestart', 'Send-TTUserMessage')
    'Réseau'                      = @('Test-TTNetwork', 'Repair-TTNetwork', 'Get-TTWifiInfo', 'Get-TTMappedDrive')
    'Profils et applications'     = @('Get-TTUserProfile', 'Reset-TTUserProfile', 'Clear-TTAppCache', 'Reset-TTOneDrive', 'Repair-TTOffice')
    'Stratégies de groupe'        = @('Invoke-TTGpUpdate', 'Get-TTGpResult')
    'Travail à distance'          = @('Connect-TTRemote', 'Send-TTWakeOnLan', 'Copy-TTFileToComputer', 'Invoke-TTScript')
    'AD : comptes utilisateurs'   = @('Find-TTUser', 'Get-TTUser', 'Unlock-TTUser', 'Reset-TTUserPassword', 'Find-TTLockoutSource')
    'AD : arrivées et départs'    = @('New-TTUser', 'Import-TTUser', 'Disable-TTUser', 'Restore-TTUser', 'Copy-TTUserGroup')
    'AD : groupes et ordinateurs' = @('Get-TTGroupMember', 'Compare-TTUserGroup', 'Get-TTEmptyGroup', 'Find-TTComputer', 'Get-TTOSReport')
    'AD : audit'                  = @('Get-TTPasswordExpiry', 'Get-TTStaleAccount', 'Get-TTADReport')
    'Sécurité et accès'           = @('Get-TTLapsPassword', 'Get-TTBitLockerKey', 'Test-TTFolderAccess')
    'Module'                      = @('Start-TechToolbox', 'Get-TTHelp', 'Test-TTCompatibility', 'Get-TTConfig', 'Set-TTConfig', 'New-TTConfigFile', 'Get-TTLog', 'New-TTPassword', 'ConvertTo-TTLogin')
}

$script:TTRecipes = [ordered]@{
    'Un utilisateur ne peut plus ouvrir de session' = @(
        ,@('Diagnostic du compte (désactivé, verrouillé, mot de passe expiré)', 'Get-TTUser marie.dupont')
        ,@('Déverrouiller et/ou réinitialiser', 'Reset-TTUserPassword marie.dupont -ToClipboard')
        ,@('Verrouillages à répétition : trouver le poste fautif', 'Find-TTLockoutSource marie.dupont -Hours 48')
        ,@('Le poste lui-même : relation d''approbation, heure, DNS', 'Test-TTNetwork')
        ,@('Profil temporaire au lieu du sien', 'Get-TTUserProfile -ComputerName PC07')
    )
    'Le poste est lent' = @(
        ,@('Charge instantanée et processus gourmands', 'Get-TTPerformance -ComputerName PC07')
        ,@('Uptime, disque, redémarrage en attente', 'Get-TTComputerReport -ComputerName PC07')
        ,@('Ce qui se lance au démarrage', 'Get-TTStartupItem -ComputerName PC07')
        ,@('Faire de la place', 'Clear-TTTempFile -ComputerName PC07 -WhatIf')
        ,@('Redémarrer proprement avec préavis', 'Restart-TTComputer -ComputerName PC07 -DelayMinutes 10')
    )
    'L''imprimante n''imprime plus' = @(
        ,@('État des imprimantes, file, joignabilité', 'Get-TTPrinterStatus -ComputerName PC07')
        ,@('Purger la file et redémarrer le spouleur', 'Repair-TTPrintSpooler -ComputerName PC07')
        ,@('Erreurs du service d''impression', "Search-TTEvent -ComputerName PC07 -LogName 'Microsoft-Windows-PrintService/Admin' -Hours 24")
    )
    'Pas d''accès à un dossier partagé' = @(
        ,@('Droits NTFS + partage, groupes imbriqués compris', 'Test-TTFolderAccess -Path \\srv\Compta -Identity marie.dupont')
        ,@('Comparer avec un collègue qui a accès', 'Compare-TTUserGroup marie.dupont paul.martin -Recursive')
        ,@('Donner les mêmes droits', 'Copy-TTUserGroup -Source paul.martin -Target marie.dupont -WhatIf')
        ,@('Lecteurs réseau de l''utilisateur', 'Get-TTMappedDrive -ComputerName PC07')
    )
    'Internet ou une application ne répond pas' = @(
        ,@('Diagnostic complet du poste', 'Test-TTNetwork -Html')
        ,@('Wi-Fi : signal, point d''accès, bande', 'Get-TTWifiInfo')
        ,@('Réparation (cache DNS, DHCP)', 'Repair-TTNetwork')
    )
    'Teams, Outlook ou OneDrive se comportent mal' = @(
        ,@('Vider le cache Teams', 'Clear-TTAppCache -App Teams -UserName marie.dupont -ComputerName PC07')
        ,@('Outlook : cache et OST', 'Clear-TTAppCache -App Outlook -UserName marie.dupont -RebuildOst -WhatIf')
        ,@('Réparer Office', 'Repair-TTOffice -ComputerName PC07')
        ,@('OneDrive (dans la session de l''utilisateur)', 'Reset-TTOneDrive')
    )
    'Une GPO ne s''applique pas' = @(
        ,@('Forcer l''application', 'Invoke-TTGpUpdate -ComputerName PC07')
        ,@('Appliquées / refusées et pourquoi', 'Get-TTGpResult -ComputerName PC07 -UserName CORP\marie.dupont -IncludeEvents')
    )
    'Arrivée d''un collaborateur' = @(
        ,@('Un compte', 'New-TTUser -Prenom Léa -Nom Garnier -Service Comptabilite -Modele paul.martin -WhatIf')
        ,@('Plusieurs comptes depuis le fichier RH', 'Import-TTUser -Path .\arrivees.csv -WhatIf')
    )
    'Départ d''un collaborateur' = @(
        ,@('Procédure complète et réversible', 'Disable-TTUser lucas.petit -Reason ''Fin de contrat''')
        ,@('Retour du collaborateur', 'Restore-TTUser lucas.petit')
    )
    'Poste perdu, écran BitLocker, mot de passe admin local' = @(
        ,@('Clé de récupération BitLocker', 'Get-TTBitLockerKey PC07 -KeyId 4A1B2C3D')
        ,@('Mot de passe LAPS', 'Get-TTLapsPassword PC07 -ToClipboard')
    )
    'Revue hebdomadaire du parc' = @(
        ,@('Santé de l''annuaire', 'Get-TTADReport')
        ,@('Inventaire et alertes des postes', 'Invoke-TTFleetReport -SearchBase ''OU=Postes''')
        ,@('Versions de Windows à mettre à jour', 'Get-TTOSReport')
        ,@('Certificats qui expirent', 'Get-TTCertificate -ComputerName SRV-WEB01 -Days 30')
    )
}

# Mots-clés supplémentaires pour Get-TTHelp -Search (vocabulaire des utilisateurs)
$script:TTKeywords = @{
    'Repair-TTPrintSpooler' = 'imprimante impression file bloquée spouleur'
    'Get-TTPrinterStatus'   = 'imprimante impression toner bourrage hors ligne'
    'Get-TTPerformance'     = 'lent lenteur rame processeur mémoire ram cpu'
    'Get-TTStartupItem'     = 'lent démarrage ouverture de session programmes'
    'Get-TTUser'            = 'connexion ouvrir session compte bloqué verrouillé mot de passe expiré'
    'Unlock-TTUser'         = 'verrouillé bloqué compte'
    'Reset-TTUserPassword'  = 'mot de passe oublié réinitialiser'
    'Find-TTLockoutSource'  = 'verrouillé bloqué reverrouillage'
    'Test-TTNetwork'        = 'internet réseau dns connexion approbation domaine'
    'Get-TTWifiInfo'        = 'wifi sans fil signal'
    'Test-TTFolderAccess'   = 'dossier partage droits accès refusé ntfs'
    'Get-TTMappedDrive'     = 'lecteur réseau partage'
    'Get-TTUserProfile'     = 'profil temporaire'
    'Reset-TTUserProfile'   = 'profil corrompu temporaire'
    'Clear-TTAppCache'      = 'teams outlook edge chrome cache'
    'Reset-TTOneDrive'      = 'onedrive synchronisation'
    'Repair-TTOffice'       = 'office word excel outlook réparer'
    'Get-TTUpdateStatus'    = 'mise à jour windows update wsus'
    'Reset-TTWindowsUpdate' = 'mise à jour windows update bloquée erreur'
    'Get-TTBitLockerKey'    = 'bitlocker récupération clé chiffrement'
    'Get-TTLapsPassword'    = 'laps administrateur local mot de passe'
    'Sync-TTTime'           = 'heure horloge kerberos décalage'
    'Get-TTBatteryHealth'   = 'batterie autonomie portable'
    'Get-TTDiskSpace'       = 'disque plein place espace'
    'Clear-TTTempFile'      = 'disque plein place nettoyage'
    'Invoke-TTGpUpdate'     = 'gpo stratégie gpupdate'
    'Get-TTGpResult'        = 'gpo stratégie gpresult appliquée'
    'Test-TTCompatibility'  = 'version windows 7 8.1 10 11 server 2008 2012 2016 2019 2022 2025 powershell wmf compatibilité ancien'
}
