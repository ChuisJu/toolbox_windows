# Référence des commandes TechToolbox 1.3.0

> Fichier généré par `Build/New-TTDocs.ps1` à partir de l'aide intégrée (`Get-Help <commande>`). Ne pas modifier à la main.

## Sommaire

- **Poste : inventaire** : [Get-TTComputerReport](#get-ttcomputerreport), [Get-TTDiskSpace](#get-ttdiskspace), [Get-TTInstalledSoftware](#get-ttinstalledsoftware), [Get-TTBatteryHealth](#get-ttbatteryhealth), [Get-TTCertificate](#get-ttcertificate), [Invoke-TTFleetReport](#invoke-ttfleetreport)
- **Poste : diagnostic** : [Get-TTPerformance](#get-ttperformance), [Get-TTRestartHistory](#get-ttrestarthistory), [Get-TTAppCrash](#get-ttappcrash), [Search-TTEvent](#search-ttevent), [Test-TTPendingReboot](#test-ttpendingreboot), [Get-TTUpdateStatus](#get-ttupdatestatus), [Get-TTStartupItem](#get-ttstartupitem), [Get-TTLoggedOnUser](#get-ttloggedonuser), [Get-TTLocalAdmin](#get-ttlocaladmin)
- **Poste : réparation** : [Repair-TTPrintSpooler](#repair-ttprintspooler), [Get-TTPrinterStatus](#get-ttprinterstatus), [Restart-TTService](#restart-ttservice), [Clear-TTTempFile](#clear-tttempfile), [Reset-TTWindowsUpdate](#reset-ttwindowsupdate), [Sync-TTTime](#sync-tttime), [Uninstall-TTSoftware](#uninstall-ttsoftware), [Restart-TTComputer](#restart-ttcomputer), [Stop-TTRestart](#stop-ttrestart), [Send-TTUserMessage](#send-ttusermessage)
- **Réseau** : [Test-TTNetwork](#test-ttnetwork), [Repair-TTNetwork](#repair-ttnetwork), [Get-TTWifiInfo](#get-ttwifiinfo), [Get-TTMappedDrive](#get-ttmappeddrive)
- **Profils et applications** : [Get-TTUserProfile](#get-ttuserprofile), [Reset-TTUserProfile](#reset-ttuserprofile), [Clear-TTAppCache](#clear-ttappcache), [Reset-TTOneDrive](#reset-ttonedrive), [Repair-TTOffice](#repair-ttoffice)
- **Stratégies de groupe** : [Invoke-TTGpUpdate](#invoke-ttgpupdate), [Get-TTGpResult](#get-ttgpresult)
- **Travail à distance** : [Connect-TTRemote](#connect-ttremote), [Send-TTWakeOnLan](#send-ttwakeonlan), [Copy-TTFileToComputer](#copy-ttfiletocomputer), [Invoke-TTScript](#invoke-ttscript)
- **AD : comptes utilisateurs** : [Find-TTUser](#find-ttuser), [Get-TTUser](#get-ttuser), [Unlock-TTUser](#unlock-ttuser), [Reset-TTUserPassword](#reset-ttuserpassword), [Find-TTLockoutSource](#find-ttlockoutsource)
- **AD : arrivées et départs** : [New-TTUser](#new-ttuser), [Import-TTUser](#import-ttuser), [Disable-TTUser](#disable-ttuser), [Restore-TTUser](#restore-ttuser), [Copy-TTUserGroup](#copy-ttusergroup)
- **AD : groupes et ordinateurs** : [Get-TTGroupMember](#get-ttgroupmember), [Compare-TTUserGroup](#compare-ttusergroup), [Get-TTEmptyGroup](#get-ttemptygroup), [Find-TTComputer](#find-ttcomputer), [Get-TTOSReport](#get-ttosreport)
- **AD : audit** : [Get-TTPasswordExpiry](#get-ttpasswordexpiry), [Get-TTStaleAccount](#get-ttstaleaccount), [Get-TTADReport](#get-ttadreport)
- **Sécurité et accès** : [Get-TTLapsPassword](#get-ttlapspassword), [Get-TTBitLockerKey](#get-ttbitlockerkey), [Test-TTFolderAccess](#test-ttfolderaccess)
- **Module** : [Start-TechToolbox](#start-techtoolbox), [Get-TTHelp](#get-tthelp), [Test-TTCompatibility](#test-ttcompatibility), [Get-TTConfig](#get-ttconfig), [Set-TTConfig](#set-ttconfig), [New-TTConfigFile](#new-ttconfigfile), [Get-TTLog](#get-ttlog), [New-TTPassword](#new-ttpassword), [ConvertTo-TTLogin](#convertto-ttlogin)

## Poste : inventaire

### Get-TTComputerReport

Fiche complète d'un ou plusieurs postes, avec alertes calculées.

Matériel, numéro de série, OS et version (23H2, 24H2...), mémoire, disque système,
réseau, utilisateur connecté, dernier démarrage, redémarrage en attente,
dernier correctif, BitLocker, Defender. Local ou à distance (WinRM), en parallèle.

**Syntaxe**

```powershell
Get-TTComputerReport [-ComputerName <String[]>] [-Credential <PSCredential>] [-Html]
```

**Exemples**

```powershell
Get-TTComputerReport
Get-TTComputerReport -ComputerName PC01, PC02 | Format-Table ComputerName, Modele, OS, UptimeJours, Alertes
Get-ADComputer -Filter * -SearchBase 'OU=Postes,DC=corp,DC=local' | Get-TTComputerReport -Html
```

### Get-TTDiskSpace

Espace libre des disques locaux, avec état OK / AVERT / KO selon les seuils.

**Syntaxe**

```powershell
Get-TTDiskSpace [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTDiskSpace -ComputerName (Get-Content .\postes.txt) | Where-Object Resultat -ne 'OK'
```

### Get-TTInstalledSoftware

Logiciels installés (machine 64/32 bits et profils utilisateurs), sans Win32_Product.

**Syntaxe**

```powershell
Get-TTInstalledSoftware [-ComputerName <String[]>] [-Name <String>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTInstalledSoftware -Name '*Office*'
Get-TTInstalledSoftware -ComputerName PC01, PC02 -Name '*Chrome*' | Select-Object ComputerName, Nom, Version
```

### Get-TTBatteryHealth

Usure de la batterie (capacité actuelle / capacité d'origine) et nombre de cycles.

**Syntaxe**

```powershell
Get-TTBatteryHealth [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTBatteryHealth -ComputerName PORTABLE12
```

### Get-TTCertificate

Certificats de l'ordinateur expirés ou expirant bientôt (magasin Personnel, et Utilisateur en local).

**Syntaxe**

```powershell
Get-TTCertificate [-ComputerName <String[]>] [-Days <Int32>] [-All] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTCertificate -Days 30 -ComputerName SRV-WEB01
```

### Invoke-TTFleetReport

Inventaire d'un parc complet : fiches, disques, redémarrages en attente, administrateurs locaux.

Cibles au choix : liste de noms, fichier texte (un poste par ligne) ou OU Active Directory.
Produit un rapport HTML et un CSV par section dans le dossier des rapports,
avec la liste des postes injoignables.

**Syntaxe**

```powershell
Invoke-TTFleetReport -ComputerName <String[]> [-IncludeLocalAdmin] [-IncludeSoftware] [-Credential <PSCredential>] [-NoOpen]
Invoke-TTFleetReport -Path <String> [-IncludeLocalAdmin] [-IncludeSoftware] [-Credential <PSCredential>] [-NoOpen]
Invoke-TTFleetReport -SearchBase <String> [-ActiveSinceDays <Int32>] [-IncludeLocalAdmin] [-IncludeSoftware] [-Credential <PSCredential>] [-NoOpen]
```

**Exemples**

```powershell
Invoke-TTFleetReport -Path C:\TP\postes.txt
Invoke-TTFleetReport -SearchBase 'OU=Postes,DC=corp,DC=local' -IncludeLocalAdmin
```

## Poste : diagnostic

### Get-TTPerformance

Instantané de charge : processeur, mémoire, disque, et les processus les plus gourmands.

Utilise les compteurs CIM (noms indépendants de la langue, contrairement à Get-Counter
dont les chemins sont traduits sur un Windows français).

**Syntaxe**

```powershell
Get-TTPerformance [-ComputerName <String[]>] [-Top <Int32>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTPerformance -ComputerName PC07
```

### Get-TTRestartHistory

Historique des arrêts et redémarrages, avec l'explication (qui, pourquoi, propre ou non).

**Syntaxe**

```powershell
Get-TTRestartHistory [-ComputerName <String[]>] [-Days <Int32>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTRestartHistory -Days 30
Get-TTRestartHistory -ComputerName PC07 | Format-Table -Wrap
```

### Get-TTAppCrash

Plantages et blocages d'applications, regroupés par application.

**Syntaxe**

```powershell
Get-TTAppCrash [-ComputerName <String[]>] [-Days <Int32>] [-Detail] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTAppCrash -Days 7
Get-TTAppCrash -ComputerName PC07 -Detail
```

### Search-TTEvent

Recherche un mot dans les journaux d'événements (Système, Application, ou autres) sur une période.

**Syntaxe**

```powershell
Search-TTEvent [-ComputerName <String[]>] [-LogName <String[]>] [-Keyword <String>] [-Id <Int32[]>] [-Level <String[]>] [-Hours <Int32>] [-MaxEvents <Int32>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Search-TTEvent -Keyword 'disque' -Hours 48 -ComputerName PC07
Search-TTEvent -LogName 'Microsoft-Windows-PrintService/Admin' -Level Error -Hours 24
```

### Test-TTPendingReboot

Indique si un redémarrage est en attente, et pourquoi.

**Syntaxe**

```powershell
Test-TTPendingReboot [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Test-TTPendingReboot -ComputerName PC01, PC02 | Where-Object EnAttente
```

### Get-TTUpdateStatus

État Windows Update : dernière installation réussie, mises à jour en attente, échecs récents, serveur WSUS.

La recherche des mises à jour en attente interroge Windows Update ou WSUS : compter 30 s à 2 min par poste.

**Syntaxe**

```powershell
Get-TTUpdateStatus [-ComputerName <String[]>] [-SkipSearch] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTUpdateStatus -ComputerName PC07
Get-TTUpdateStatus -ComputerName PC07 -SkipSearch
```

### Get-TTStartupItem

Tout ce qui se lance au démarrage ou à l'ouverture de session (clés Run, dossiers Démarrage, tâches planifiées).

**Syntaxe**

```powershell
Get-TTStartupItem [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTStartupItem -ComputerName PC07 | Format-Table Source, Nom, Utilisateur, Commande -Wrap
```

### Get-TTLoggedOnUser

Sessions ouvertes (console et bureau à distance), via quser.

**Syntaxe**

```powershell
Get-TTLoggedOnUser [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTLoggedOnUser -ComputerName PC02
```

### Get-TTLocalAdmin

Membres du groupe Administrateurs local (quelle que soit la langue), avec contrôle de la liste autorisée.

Contourne le bug de Get-LocalGroupMember avec les SID orphelins (repli ADSI).
La liste autorisée vient de la configuration (LocalAdmin.Allowed, jokers acceptés).

**Syntaxe**

```powershell
Get-TTLocalAdmin [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTLocalAdmin -ComputerName PC01, PC02 | Where-Object -not Autorise
```

## Poste : réparation

### Repair-TTPrintSpooler

Débloque l'impression : arrêt du spouleur, purge des travaux bloqués, redémarrage.

**Syntaxe**

```powershell
Repair-TTPrintSpooler [-ComputerName <String[]>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Repair-TTPrintSpooler -ComputerName PC07
```

### Get-TTPrinterStatus

Imprimantes installées sur le poste : état, pilote, port, adresse, travaux en attente, joignabilité.

Les connexions d'imprimantes partagées propres à un utilisateur (\\serveur\imprimante)
ne sont visibles que dans sa session.

**Syntaxe**

```powershell
Get-TTPrinterStatus [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTPrinterStatus -ComputerName PC07 | Where-Object Resultat -ne 'OK'
```

### Restart-TTService

Redémarre un service (et ses dépendants) sur un ou plusieurs postes, puis affiche son état.

**Syntaxe**

```powershell
Restart-TTService -Name <String[]> [-ComputerName <String[]>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Restart-TTService -Name Spooler, wuauserv -ComputerName PC07
```

### Clear-TTTempFile

Nettoie les fichiers temporaires (Windows, profils, cache Windows Update, corbeille).

Ne supprime que les fichiers plus anciens que -OlderThanDays (défaut : configuration).
-WhatIf calcule l'espace récupérable sans rien supprimer, y compris à distance.

**Syntaxe**

```powershell
Clear-TTTempFile [-ComputerName <String[]>] [-OlderThanDays <Int32>] [-IncludeUpdateCache] [-IncludeRecycleBin] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Clear-TTTempFile -WhatIf
Clear-TTTempFile -ComputerName PC07 -IncludeUpdateCache -IncludeRecycleBin
```

### Reset-TTWindowsUpdate

Réinitialise les composants Windows Update (mises à jour bloquées, erreurs 0x8024xxxx).

Arrête wuauserv, bits, cryptsvc et msiserver, renomme SoftwareDistribution et catroot2
(sauvegarde horodatée, pas de suppression), puis redémarre les services.

**Syntaxe**

```powershell
Reset-TTWindowsUpdate [-ComputerName <String[]>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Reset-TTWindowsUpdate -ComputerName PC07 -Confirm:$false
```

### Sync-TTTime

Resynchronise l'horloge (w32tm /resync) et affiche la source de temps et le décalage.

Un décalage de plus de 5 minutes avec le contrôleur de domaine bloque Kerberos (ouverture de session, accès aux partages).

**Syntaxe**

```powershell
Sync-TTTime [-ComputerName <String[]>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Sync-TTTime -ComputerName PC07
```

### Uninstall-TTSoftware

Désinstalle silencieusement un logiciel (MSI ou programme fournissant une désinstallation silencieuse).

-WhatIf liste ce qui serait désinstallé. Plusieurs correspondances : préciser le nom ou ajouter -All.
Les programmes sans désinstallation silencieuse connue sont signalés, pas lancés
(une fenêtre bloquerait la session distante).

**Syntaxe**

```powershell
Uninstall-TTSoftware -Name <String> [-ComputerName <String[]>] [-All] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Uninstall-TTSoftware -Name '*Adobe Acrobat Reader*' -ComputerName PC07 -WhatIf
```

### Restart-TTComputer

Redémarrage courtois : vérifie les sessions, prévient l'utilisateur, redémarre après un délai.

Utilise shutdown.exe /r /t : l'utilisateur voit une notification Windows et le compte à rebours.
Annulation possible avec Stop-TTRestart.

**Syntaxe**

```powershell
Restart-TTComputer -ComputerName <String[]> [-DelayMinutes <Int32>] [-Message <String>] [-Force] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Restart-TTComputer -ComputerName PC07 -DelayMinutes 10
Restart-TTComputer -ComputerName PC07, PC08 -DelayMinutes 0 -Force -Confirm:$false
```

### Stop-TTRestart

Annule un redémarrage programmé (shutdown /a).

**Syntaxe**

```powershell
Stop-TTRestart [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Stop-TTRestart -ComputerName PC07
```

### Send-TTUserMessage

Affiche un message à tous les utilisateurs connectés d'un ou plusieurs postes.

**Syntaxe**

```powershell
Send-TTUserMessage [-ComputerName <String[]>] -Message <String> [-Seconds <Int32>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Send-TTUserMessage -ComputerName PC07 -Message 'Intervention dans 10 minutes, enregistrez vos documents.'
```

## Réseau

### Test-TTNetwork

Diagnostic réseau complet du poste local, du câble jusqu'au domaine et à Internet.

Carte active, passerelle, serveurs DNS, résolution, découverte des contrôleurs de domaine (SRV),
ports du domaine, canal sécurisé, décalage horaire avec le DC (Kerberos), proxy, Internet,
applications métier de la configuration (Network.ExtraTargets).
Chaque test renvoie OK / AVERT / KO avec un conseil.

**Syntaxe**

```powershell
Test-TTNetwork [-Html]
```

**Exemples**

```powershell
Test-TTNetwork
Test-TTNetwork -Html
Test-TTNetwork | Where-Object Resultat -ne 'OK'
```

### Repair-TTNetwork

Réparation réseau du poste local : niveau Light (sans coupure durable) ou Full (redémarrage requis).

Light : vidage du cache DNS, réenregistrement DNS, renouvellement DHCP.
Full  : Light + réinitialisation Winsock et pile TCP/IP (redémarrage nécessaire).
À lancer sur le poste concerné : le renouvellement DHCP coupe une session distante.

**Syntaxe**

```powershell
Repair-TTNetwork [-Level <String>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Repair-TTNetwork
Repair-TTNetwork -Level Full -Confirm:$false
```

### Get-TTWifiInfo

Connexion Wi-Fi : réseau, point d'accès, signal, canal, débits, bande.

Lit netsh wlan show interfaces (sortie traduite : analyse indépendante de la langue).
Windows 11 24H2 et suivants : les services de localisation doivent être autorisés,
sinon le SSID n'est pas communiqué.

**Syntaxe**

```powershell
Get-TTWifiInfo [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTWifiInfo -ComputerName PORTABLE12
```

### Get-TTMappedDrive

Lecteurs réseau mappés de chaque utilisateur connecté (lettre, chemin, compte).

Lit les ruches chargées (HKEY_USERS\<SID>\Network) : seuls les lecteurs persistants
des utilisateurs ayant une session ouverte apparaissent.

**Syntaxe**

```powershell
Get-TTMappedDrive [-ComputerName <String[]>] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTMappedDrive -ComputerName PC07
```

## Profils et applications

### Get-TTUserProfile

Profils utilisateurs d'un poste : chemin, chargé ou non, dernière utilisation, anomalies.

Détecte les profils temporaires (TEMP), les clés .bak (cause classique de
« Nous ne pouvons pas nous connecter à votre compte ») et les dossiers orphelins.

**Syntaxe**

```powershell
Get-TTUserProfile [-ComputerName <String[]>] [-Size] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTUserProfile -ComputerName PC07
Get-TTUserProfile -ComputerName PC07 -Size | Sort-Object TailleGo -Descending
```

### Reset-TTUserProfile

Réinitialise un profil corrompu : un profil neuf est créé à la prochaine connexion, l'ancien est conservé.

1. Refuse si le profil est chargé (utilisateur connecté)
2. Exporte la clé ProfileList (C:\ProgramData\TechToolbox\Backup)
3. Renomme le dossier en <nom>.old_<date> (données récupérables)
4. Supprime la clé ProfileList (et sa variante .bak)
Les données (Bureau, Documents, favoris...) sont à recopier depuis le dossier .old.

**Syntaxe**

```powershell
Reset-TTUserProfile [-ComputerName <String>] -UserName <String> [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Reset-TTUserProfile -ComputerName PC07 -UserName marie.dupont -WhatIf
```

### Clear-TTAppCache

Vide le cache de Teams, Outlook, Edge ou Chrome pour un utilisateur, en local ou à distance.

Ferme l'application pour cet utilisateur uniquement, puis vide son cache.
Teams : nouveau Teams et Teams classique. Outlook : RoamCache et carnets hors connexion ;
-RebuildOst renomme aussi les .ost (resynchronisation complète au prochain lancement).
Ne touche ni aux messages, ni aux fichiers, ni aux mots de passe enregistrés.

**Syntaxe**

```powershell
Clear-TTAppCache -App <String[]> -UserName <String> [-ComputerName <String[]>] [-RebuildOst] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Clear-TTAppCache -App Teams -UserName marie.dupont -ComputerName PC07
Clear-TTAppCache -App Outlook -UserName marie.dupont -RebuildOst -WhatIf
```

### Reset-TTOneDrive

Réinitialise OneDrive (onedrive.exe /reset) pour l'utilisateur connecté, puis le relance.

À lancer dans la session de l'utilisateur (console NON administrateur) :
OneDrive est une application par utilisateur. Les fichiers ne sont pas supprimés,
la synchronisation repart de zéro (peut être longue).

**Syntaxe**

```powershell
Reset-TTOneDrive [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Reset-TTOneDrive
```

### Repair-TTOffice

Lance la réparation de Microsoft 365 Apps / Office Click-to-Run (rapide ou en ligne).

Quick : quelques minutes, sans Internet. Online : réinstallation complète (téléchargement).
Les applications Office ouvertes sont fermées. La réparation continue en arrière-plan.

**Syntaxe**

```powershell
Repair-TTOffice [-ComputerName <String[]>] [-Type <String>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Repair-TTOffice -ComputerName PC07
Repair-TTOffice -ComputerName PC07 -Type Online -Confirm:$false
```

## Stratégies de groupe

### Invoke-TTGpUpdate

Force l'application des stratégies de groupe sur un ou plusieurs postes.

Si la console GPMC est installée, utilise Invoke-GPUpdate : stratégies ordinateur ET
utilisateurs connectés (via une tâche planifiée sur le poste ; règles de pare-feu
« Gestion à distance des tâches planifiées » nécessaires).
Sinon, gpupdate /target:computer via WinRM : à distance, gpupdate /target:user
s'appliquerait à la session du technicien, pas à celle de l'utilisateur.

**Syntaxe**

```powershell
Invoke-TTGpUpdate [-ComputerName <String[]>] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Invoke-TTGpUpdate -ComputerName PC07
```

### Get-TTGpResult

Résumé lisible des stratégies appliquées ou refusées sur un poste, et pourquoi.

Analyse le rapport XML de gpresult : GPO appliquées, refusées (droits, filtre WMI,
désactivée, lien désactivé, vide), plus les erreurs de traitement des dernières 24 h
du journal GroupPolicy. -UserName ajoute la partie utilisateur (l'utilisateur doit
avoir déjà ouvert une session sur le poste).

**Syntaxe**

```powershell
Get-TTGpResult [-ComputerName <String>] [-UserName <String>] [-IncludeEvents] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Get-TTGpResult -ComputerName PC07
Get-TTGpResult -ComputerName PC07 -UserName CORP\marie.dupont | Where-Object Statut -ne 'Appliquée'
```

## Travail à distance

### Connect-TTRemote

Ouvre l'outil graphique adapté vers un poste : bureau à distance, assistance, C$, gestion, journaux, services.

Rdp        : mstsc /v:poste
Assistance : msra /offerra poste (proposition d'assistance, l'utilisateur accepte)
Explorer   : \\poste\c$
Gestion    : compmgmt.msc /computer:poste
Journaux   : eventvwr poste
Services   : services.msc /computer:poste

**Syntaxe**

```powershell
Connect-TTRemote -ComputerName <String> [-Mode <String>]
```

**Exemples**

```powershell
Connect-TTRemote PC07 -Mode Assistance
```

### Send-TTWakeOnLan

Allume des postes à distance (Wake-on-LAN) à partir de leur adresse MAC.

Accepte le pipeline d'un inventaire (propriété MAC de Get-TTComputerReport ou d'un CSV).
Le Wake-on-LAN doit être activé dans le BIOS et la carte réseau ; le paquet de diffusion
ne traverse pas les routeurs : lancer depuis le même réseau, ou préciser -Broadcast.

**Syntaxe**

```powershell
Send-TTWakeOnLan -MacAddress <String[]> [-Broadcast <String>] [-Port <Int32>]
```

**Exemples**

```powershell
Send-TTWakeOnLan -MacAddress 00-1A-2B-3C-4D-5E
Import-Csv .\Inventaire.csv -Delimiter ';' | Send-TTWakeOnLan -Broadcast 192.168.20.255
```

### Copy-TTFileToComputer

Copie des fichiers ou dossiers vers plusieurs postes via WinRM (sans partage administratif).

**Syntaxe**

```powershell
Copy-TTFileToComputer -Path <String[]> -Destination <String> -ComputerName <String[]> [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Copy-TTFileToComputer -Path .\Outils\* -Destination C:\Temp\Outils -ComputerName PC07, PC08
```

### Invoke-TTScript

Exécute un script .ps1 sur plusieurs postes en parallèle, avec trace (empreinte SHA256 du script) et rapport.

Le script est lu localement puis envoyé : il n'a pas besoin d'exister sur les postes.
Chaque objet renvoyé est complété par ComputerName. -Report produit un CSV dans le dossier des rapports.

**Syntaxe**

```powershell
Invoke-TTScript -Path <String> -ComputerName <String[]> [-ArgumentList <Object[]>] [-Report] [-Credential <PSCredential>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Invoke-TTScript -Path .\Verif-Antivirus.ps1 -ComputerName (Get-Content .\postes.txt) -Report
```

## AD : comptes utilisateurs

### Find-TTUser

Recherche souple : un morceau de nom, prénom, login, mail ou téléphone.

**Syntaxe**

```powershell
Find-TTUser -Search <String> [-First <Int32>]
```

**Exemples**

```powershell
Find-TTUser dup
Find-TTUser 4567 | Get-TTUser
```

### Get-TTUser

Fiche de support d'un compte : état, verrouillage, mot de passe, dernière connexion, groupes, et diagnostic.

Interroge le PDC (référence des verrouillages et des mots de passe).
La colonne Diagnostic résume ce qui empêche l'utilisateur de se connecter.

**Syntaxe**

```powershell
Get-TTUser -Identity <String[]>
```

**Exemples**

```powershell
Get-TTUser julie.bernard
Find-TTUser dup | Get-TTUser | Format-List
```

### Unlock-TTUser

Déverrouille un compte, ou tous les comptes verrouillés (sélection dans une fenêtre).

**Syntaxe**

```powershell
Unlock-TTUser -Identity <String[]> [-WhatIf] [-Confirm]
Unlock-TTUser -All [-Select] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Unlock-TTUser julie.bernard
Unlock-TTUser -All -Select
```

### Reset-TTUserPassword

Réinitialise un mot de passe : généré automatiquement (ou saisi), changement imposé, déverrouillage.

Le mot de passe généré est affiché une seule fois et peut être copié dans le presse-papiers.
Il n'est jamais écrit dans le journal.

**Syntaxe**

```powershell
Reset-TTUserPassword -Identity <String> [-Password <SecureString>] [-NoChangeAtLogon] [-NoUnlock] [-ToClipboard] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Reset-TTUserPassword julie.bernard -ToClipboard
Reset-TTUserPassword julie.bernard -Password (Read-Host -AsSecureString)
```

### Find-TTLockoutSource

Trouve le poste à l'origine des verrouillages (événement 4740 sur le PDC).

Le poste indiqué utilise un ancien mot de passe : lecteur réseau, tâche planifiée,
service, smartphone (messagerie), session RDP restée ouverte, Gestionnaire d'identification.
Nécessite le droit de lire le journal Sécurité du PDC.

**Syntaxe**

```powershell
Find-TTLockoutSource [-Identity <String>] [-Hours <Int32>] [-AllDomainControllers]
```

**Exemples**

```powershell
Find-TTLockoutSource julie.bernard -Hours 48
Find-TTLockoutSource -Hours 4
```

## AD : arrivées et départs

### New-TTUser

Crée un compte selon les règles de l'organisation (login, OU, UPN, groupes, mot de passe).

- Login généré selon AD.LoginFormat, sans accent, unique (suffixe 2, 3... si déjà pris)
- Nom (CN) rendu unique dans l'OU en cas d'homonyme
- Groupes : AD.DefaultGroups + AD.DepartmentGroups[Service] + groupes d'un compte modèle
- Mot de passe généré si non fourni, changement imposé à la première connexion
Renvoie le compte créé et le mot de passe temporaire.

**Syntaxe**

```powershell
New-TTUser -Prenom <String> -Nom <String> [-Service <String>] [-Fonction <String>] [-Telephone <String>] [-Manager <String>] [-Modele <String>] [-Path <String>] [-Password <SecureString>] [-Disabled] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
New-TTUser -Prenom 'Hélène' -Nom "D'Arc" -Service RH -Fonction 'Chargée de recrutement' -WhatIf
New-TTUser -Prenom Léa -Nom Garnier -Service Comptabilite -Modele paul.martin -Manager marie.dupont
```

### Import-TTUser

Création en masse depuis un CSV, avec correspondance de colonnes configurable et rapport.

Colonnes reconnues via Import.ColumnMap : Prenom, Nom, Service, Fonction, Telephone, Manager, Modele.
Chaque ligne est traitée indépendamment : une erreur n'arrête pas l'import.
Le rapport (CSV) est écrit dans le dossier des rapports. Les mots de passe n'y figurent
qu'avec -IncludePassword (fichier à transmettre puis supprimer).

**Syntaxe**

```powershell
Import-TTUser -Path <String> [-Delimiter <String>] [-Encoding <String>] [-IncludePassword] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Import-TTUser -Path C:\TP\nouveaux_arrivants.csv -WhatIf
Import-TTUser -Path .\arrivees.csv -Encoding Default -IncludePassword
```

### Disable-TTUser

Procédure de départ complète et réversible.

1. Sauvegarde JSON (groupes, OU, responsable, description) dans ReportPath\Departs
2. Description horodatée (date, technicien, motif)
3. Désactivation + mot de passe aléatoire (coupe les accès mémorisés)
4. Retrait des groupes (sauf groupe principal)
5. Déplacement dans l'OU des comptes désactivés
Chaque étape est paramétrable dans AD.Departure. Restore-TTUser annule l'opération.

**Syntaxe**

```powershell
Disable-TTUser -Identity <String[]> [-Reason <String>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Disable-TTUser lucas.petit -Reason 'Fin de contrat' -WhatIf
```

### Restore-TTUser

Annule une procédure de départ à partir de sa sauvegarde JSON (retour d'un collaborateur).

**Syntaxe**

```powershell
Restore-TTUser -Identity <String> [-WhatIf] [-Confirm]
Restore-TTUser -BackupFile <String> [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Restore-TTUser lucas.petit            # dernière sauvegarde du compte
Restore-TTUser -BackupFile '...\Departs\lucas.petit_20261204_1012.json' -WhatIf
```

### Copy-TTUserGroup

« Mêmes droits que » : copie les groupes d'un compte vers un autre (ajout ou miroir).

-Mode Add    : ajoute les groupes manquants (défaut)
-Mode Mirror : ajoute les manquants ET retire ceux que le modèle n'a pas
Le groupe principal (Utilisateurs du domaine) est toujours ignoré.

**Syntaxe**

```powershell
Copy-TTUserGroup -Source <String> -Target <String> [-Mode <String>] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Copy-TTUserGroup -Source paul.martin -Target marie.dupont -WhatIf
```

## AD : groupes et ordinateurs

### Get-TTGroupMember

Membres d'un groupe (imbrications comprises), avec état du compte, service et dernière connexion.

**Syntaxe**

```powershell
Get-TTGroupMember -Identity <String> [-Recursive]
```

**Exemples**

```powershell
Get-TTGroupMember GRP_Compta -Recursive | Export-Csv .\Compta.csv -NoTypeInformation -Delimiter ';' -Encoding UTF8
```

### Compare-TTUserGroup

Compare les groupes de deux comptes : communs, seulement chez l'un, seulement chez l'autre.

Idéal avant « mêmes droits que » ou pour comprendre pourquoi un collègue a accès et pas l'autre.
-Recursive compare aussi les groupes obtenus par imbrication.

**Syntaxe**

```powershell
Compare-TTUserGroup -Reference <String> -Difference <String> [-Recursive]
```

**Exemples**

```powershell
Compare-TTUserGroup marie.dupont paul.martin
Compare-TTUserGroup marie.dupont paul.martin -Recursive | Where-Object Present -ne 'Les deux'
```

### Get-TTEmptyGroup

Groupes sans aucun membre (candidats au ménage), hors groupes système.

**Syntaxe**

```powershell
Get-TTEmptyGroup [-SearchBase <String>]
```

**Exemples**

```powershell
Get-TTEmptyGroup -SearchBase 'OU=Groupes'
```

### Find-TTComputer

Retrouve un poste par un morceau de nom, de description (souvent le nom de l'utilisateur) ou de responsable.

**Syntaxe**

```powershell
Find-TTComputer -Search <String> [-ResolveIP] [-First <Int32>]
```

**Exemples**

```powershell
Find-TTComputer dupont
Find-TTComputer PC0 -ResolveIP
```

### Get-TTOSReport

Répartition des versions de Windows du parc (d'après l'AD) et postes à mettre à jour.

Traduit les numéros de build (22631 = 23H2, 26100 = 24H2…) et signale les versions
inférieures au seuil OS.MinimumClientBuild de la configuration, et Windows 10 (fin de support).
Seuls les ordinateurs actifs connectés depuis -ActiveSinceDays sont comptés.

**Syntaxe**

```powershell
Get-TTOSReport [-SearchBase <String>] [-ActiveSinceDays <Int32>] [-Detail]
```

**Exemples**

```powershell
Get-TTOSReport
Get-TTOSReport -Detail | Where-Object AMettreAJour
```

## AD : audit

### Get-TTPasswordExpiry

Comptes dont le mot de passe expire dans les N prochains jours (ou a déjà expiré).

**Syntaxe**

```powershell
Get-TTPasswordExpiry [-Days <Int32>] [-SearchBase <String>] [-IncludeExpired]
```

**Exemples**

```powershell
Get-TTPasswordExpiry -Days 14 | Export-Csv .\expiration.csv -NoTypeInformation -Delimiter ';' -Encoding UTF8
```

### Get-TTStaleAccount

Comptes utilisateurs ou ordinateurs actifs mais inutilisés depuis N jours (et jamais utilisés).

Un compte jamais connecté n'est retenu que s'il a été créé il y a plus de N jours.
LastLogonDate est répliquée avec 9 à 14 jours de retard : fiable au-delà de 30 jours.
-Disable désactive les comptes trouvés (avec -WhatIf / confirmation).

**Syntaxe**

```powershell
Get-TTStaleAccount [-Type <String>] [-Days <Int32>] [-SearchBase <String>] [-Disable] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
Get-TTStaleAccount -Type User -Days 90
Get-TTStaleAccount -Type Computer -Days 120 -Disable -WhatIf
```

### Get-TTADReport

Rapport HTML de santé de l'annuaire : verrouillés, mots de passe qui expirent, inactifs, désactivés, ordinateurs obsolètes.

**Syntaxe**

```powershell
Get-TTADReport [-SearchBase <String>] [-NoOpen]
```

**Exemples**

```powershell
Get-TTADReport
Get-TTADReport -SearchBase 'OU=Agence Lyon' -NoOpen      # (à planifier chaque lundi)
```

## Sécurité et accès

### Get-TTLapsPassword

Mot de passe administrateur local géré par LAPS (Windows LAPS ou LAPS « historique »).

Windows LAPS (module LAPS, Windows 11 / Server 2019+ à jour) est utilisé s'il est présent,
sinon l'attribut ms-Mcs-AdmPwd de l'ancien LAPS. Chaque consultation est journalisée,
jamais le mot de passe lui-même. Nécessite la délégation de lecture LAPS sur l'OU.

**Syntaxe**

```powershell
Get-TTLapsPassword -ComputerName <String[]> [-ToClipboard]
```

**Exemples**

```powershell
Get-TTLapsPassword PC07 -ToClipboard
```

### Get-TTBitLockerKey

Clé de récupération BitLocker sauvegardée dans l'AD pour un poste.

-KeyId : les premiers caractères de l'identifiant affiché sur l'écran de récupération
(« ID de clé de récupération »), pour retrouver la bonne clé quand il y en a plusieurs.
Chaque consultation est journalisée. Nécessite le droit de lecture sur msFVE-RecoveryInformation.

**Syntaxe**

```powershell
Get-TTBitLockerKey -ComputerName <String> [-KeyId <String>]
```

**Exemples**

```powershell
Get-TTBitLockerKey PC07
Get-TTBitLockerKey PC07 -KeyId 4A1B2C3D
```

### Test-TTFolderAccess

« Pourquoi n'a-t-il pas accès à ce dossier ? » : droits NTFS et de partage d'un utilisateur, groupes imbriqués compris.

Croise les groupes de l'utilisateur (tokenGroups : groupes imbriqués inclus) avec :
- les entrées NTFS du dossier (refus prioritaires),
- les autorisations du partage si le chemin est en \\serveur\partage (WinRM vers le serveur).
L'accès effectif retenu est le plus restrictif des deux. C'est une estimation :
les groupes locaux du serveur de fichiers et les règles d'accès conditionnel ne sont pas évalués
(onglet Sécurité > Avancé > Accès effectif pour une vérification exacte).
Le technicien doit pouvoir lire les ACL du dossier.

**Syntaxe**

```powershell
Test-TTFolderAccess -Path <String> -Identity <String> [-Detail] [-Credential <PSCredential>]
```

**Exemples**

```powershell
Test-TTFolderAccess -Path \\srv-fichiers\Compta\Clotures -Identity marie.dupont
Test-TTFolderAccess -Path \\srv-fichiers\Compta -Identity marie.dupont -Detail
```

## Module

### Start-TechToolbox

Menu interactif de la boîte à outils (alias : tt).

Toutes les fonctions du module, accessibles sans connaître leur syntaxe.
H : aide ; ?n : aide de l'action n ; R : recettes de dépannage ;
G : dernier résultat dans une grille ; E : export CSV ; L : journal ; C : configuration.

**Syntaxe**

```powershell
Start-TechToolbox [-ConfigPath <String>]
```

**Exemples**

```powershell
Start-TechToolbox
Start-TechToolbox -ConfigPath \\srv\it$\TechToolbox\ClientA.psd1
```

### Get-TTHelp

Aide de la boîte à outils : commandes par thème, recettes de dépannage, recherche, aide d'une commande.

Sans paramètre : sommaire des commandes par thème, avec une ligne de description.
-Command  : aide détaillée et exemples d'une commande.
-Search   : commandes dont le nom ou la description contient le mot cherché.
-Recipes  : « recettes » de dépannage (symptôme -> commandes dans l'ordre).
-Topic    : thème du sommaire (Réseau, AD, Profils...).
Voir aussi : Get-Help about_TechToolbox

**Syntaxe**

```powershell
Get-TTHelp [-Topic <String>]
Get-TTHelp [-Command <String>] [-Full]
Get-TTHelp [-Search <String>]
Get-TTHelp [-Recipes]
```

**Exemples**

```powershell
Get-TTHelp
Get-TTHelp Test-TTFolderAccess
Get-TTHelp -Search imprimante
Get-TTHelp -Recipes
```

### Test-TTCompatibility

Indique ce que la boîte à outils peut faire sur un poste : versions de Windows et de PowerShell, WinRM, composants présents.

Niveau Complet  : Windows 8.1 / Server 2012 R2 et suivants avec PowerShell 4+ (tout fonctionne).
Niveau Dégradé  : Windows 7 / Server 2008 R2 / Windows 8 avec PowerShell 3+ : les commandes
utilisent automatiquement des équivalents WMI (réseau, disques, imprimantes,
BitLocker, antivirus) ; les tâches planifiées ne sont pas analysées.
Non supporté    : PowerShell 2.0 (installer WMF 5.1), ou WinRM inaccessible.
-Self contrôle le poste du technicien : édition de PowerShell, modules AD / GPMC / LAPS, grille graphique.

**Syntaxe**

```powershell
Test-TTCompatibility [-ComputerName <String[]>] [-Credential <PSCredential>]
Test-TTCompatibility [-Self]
```

**Exemples**

```powershell
Test-TTCompatibility -ComputerName PC07, SRV-OLD01
Test-TTCompatibility -Self
Get-ADComputer -Filter * -SearchBase 'OU=Postes,DC=corp,DC=local' | Test-TTCompatibility | Where-Object Niveau -ne 'Complet'
```

### Get-TTConfig

Renvoie la configuration active (défauts du module + fichier de l'organisation).

Ordre de recherche du fichier de l'organisation :
1. Chemin passé à Set-TTConfig -Path
2. Variable d'environnement TECHTOOLBOX_CONFIG
3. %ProgramData%\TechToolbox\TechToolbox.config.psd1
Les clés absentes du fichier gardent leur valeur par défaut.

**Syntaxe**

```powershell
Get-TTConfig [-Source] [-Reload]
```

**Exemples**

```powershell
(Get-TTConfig).AD.UserOU
Get-TTConfig -Source
```

### Set-TTConfig

Charge un autre fichier de configuration pour la session (ex. un fichier par client).

**Syntaxe**

```powershell
Set-TTConfig -Path <String>
Set-TTConfig -Reset
```

**Exemples**

```powershell
Set-TTConfig -Path \\srv\it$\TechToolbox\ClientA.psd1
Set-TTConfig -Reset
```

### New-TTConfigFile

Copie la configuration par défaut à l'emplacement de l'organisation, pour la personnaliser.

**Syntaxe**

```powershell
New-TTConfigFile [-Path <String>] [-Force] [-Open] [-WhatIf] [-Confirm]
```

**Exemples**

```powershell
New-TTConfigFile                       # %ProgramData%\TechToolbox\TechToolbox.config.psd1
New-TTConfigFile -Path C:\Temp\ClientA.psd1 -Open
```

### Get-TTLog

Lit le journal des actions (qui a fait quoi, quand, sur quelle cible).

**Syntaxe**

```powershell
Get-TTLog [-Days <Int32>] [-Level <String[]>] [-Target <String>] [-User <String>]
```

**Exemples**

```powershell
Get-TTLog -Days 7 -Level Action | Out-GridView
Get-TTLog -Target julie.bernard
```

### New-TTPassword

Génère un mot de passe aléatoire robuste (générateur cryptographique, sans caractères ambigus).

Au moins une majuscule, une minuscule, un chiffre et un caractère spécial.
Jeux de caractères et longueur par défaut : section Password de la configuration.

**Syntaxe**

```powershell
New-TTPassword [-Length <Int32>] [-AsSecureString]
```

**Exemples**

```powershell
New-TTPassword
New-TTPassword -Length 20 | Set-Clipboard
```

### ConvertTo-TTLogin

Fabrique un login normalisé (sans accent, ligature, espace ni apostrophe) selon le format de la configuration.

Jetons du format : {prenom} {nom} {p} (initiale du prénom) {n} (initiale du nom).
Longueur limitée à AD.LoginMaxLength (20 par défaut, limite du sAMAccountName).

**Syntaxe**

```powershell
ConvertTo-TTLogin -Prenom <String> -Nom <String> [-Format <String>] [-MaxLength <Int32>]
```

**Exemples**

```powershell
ConvertTo-TTLogin -Prenom 'Hélène' -Nom "D'Arc"                 # helene.darc
ConvertTo-TTLogin -Prenom 'Marie' -Nom 'Dupont' -Format '{p}{nom}'  # mdupont
```
