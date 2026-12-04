# Historique des versions

## 1.3.0

### Compatibilité entre versions de Windows et de PowerShell
- Couche de compatibilité injectée automatiquement sur chaque poste cible : commandes modernes si présentes, sinon équivalents WMI / outils natifs (réseau, disques, imprimantes, BitLocker, antivirus, DNS, processus par utilisateur, corbeille).
- Postes pris en charge : Windows 7 SP1 à Windows 11, Server 2008 R2 à 2025 (PowerShell 3.0 minimum, message explicite en PowerShell 2.0).
- Éditions Famille (sans `quser` ni `msg`) et Server Core (sans grille graphique) gérées.
- Antivirus tiers détectés via le Centre de sécurité ; systèmes hors support signalés dans l'inventaire.
- Version de Windows lisible sur toutes les versions (DisplayVersion, ReleaseId ou build) ; correction du libellé « Windows 10 » sur certaines images Windows 11.
- PowerShell 7 : CSV toujours en UTF-8 avec BOM, encodage « ANSI » réel à l'import.
- Nouvelle commande `Test-TTCompatibility` (postes cibles et poste du technicien), actions 74 et 75 du menu.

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
