# Historique des versions

## 1.2.0

### Ajouts
- **Diagnostic poste** : `Get-TTPerformance` (CPU, RAM, disque, processus gourmands), `Get-TTStartupItem`, `Get-TTUpdateStatus` (Windows Update / WSUS), `Search-TTEvent`.
- **Matériel** : `Get-TTBatteryHealth` (usure, cycles), `Get-TTCertificate` (expirations).
- **Réseau et partages** : `Get-TTWifiInfo`, `Get-TTMappedDrive`, `Get-TTPrinterStatus`.
- **Réparation** : `Restart-TTService`, `Sync-TTTime`, `Uninstall-TTSoftware` (silencieuse, avec simulation).
- **Travail à distance** : `Connect-TTRemote` (RDP, assistance, C$, gestion, journaux, services), `Send-TTWakeOnLan`, `Copy-TTFileToComputer`, `Invoke-TTScript` (empreinte SHA256 journalisée).
- **Active Directory** : `Compare-TTUserGroup`, `Get-TTGroupMember`, `Get-TTEmptyGroup`, `Find-TTComputer`, `Get-TTOSReport` (versions de Windows du parc).
- **Aide** : `Get-TTHelp` (thèmes, recherche avec le vocabulaire des utilisateurs, recettes de dépannage, aide détaillée), `about_TechToolbox`, touches `H`, `?n` et `R` dans le menu.
- **Documentation** : README complet, `docs/Commandes.md` généré par `Build/New-TTDocs.ps1`.
- **Inventaire** : adresse MAC dans `Get-TTComputerReport` (utilisable par `Send-TTWakeOnLan`).
- **Configuration** : section `OS` (seuil de build, correspondance build → version).
- **Tests** : qualité du module (aide, catalogue, `-WhatIf`, encodage).

## 1.1.0

### Ajouts
- `Get-TTLapsPassword`, `Get-TTBitLockerKey` (consultations journalisées, jamais les valeurs).
- `Invoke-TTGpUpdate`, `Get-TTGpResult` (GPO appliquées / refusées et pourquoi).
- `Get-TTUserProfile`, `Reset-TTUserProfile` (profil temporaire ou corrompu).
- `Clear-TTAppCache` (Teams, Outlook, Edge, Chrome), `Reset-TTOneDrive`, `Repair-TTOffice`.
- `Test-TTFolderAccess` (droits NTFS + partage, groupes imbriqués, refus prioritaires).

## 1.0.0

Première version : inventaire et dépannage des postes (local et distant), diagnostic réseau,
support et cycle de vie des comptes AD, rapports HTML/CSV, journal des actions, configuration
par organisation, menu interactif, installeur.
