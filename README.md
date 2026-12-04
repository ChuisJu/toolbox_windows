# TechToolbox

**La boîte à outils PowerShell du technicien de proximité.**
Inventorier, diagnostiquer et réparer les postes Windows, gérer les comptes Active Directory, produire des rapports, le tout avec des commandes homogènes, sur un poste ou sur cent, avec ou sans connaître PowerShell.

```powershell
Import-Module TechToolbox
tt                      # menu interactif : aucune syntaxe à connaître
Get-TTHelp              # toutes les commandes par thème
Get-TTHelp -Recipes     # que faire pour tel symptôme
```

| | |
|---|---|
| **Commandes** | 70, en 13 thèmes |
| **Cibles** | Windows 7 à 11, Windows Server 2008 R2 à 2025 (voir [compatibilité](#3-bis-compatibilité-des-versions-de-windows)), Active Directory |
| **PowerShell** | Windows PowerShell 5.1 (recommandé) ou PowerShell 7 sur le poste du technicien ; 3.0 minimum sur les postes cibles |
| **Configuration** | Un fichier `.psd1` par organisation : le même module sert chez tous les clients |
| **Traçabilité** | Chaque action est journalisée ; rapports HTML et CSV |

---

## Sommaire

1. [Ce que fait la boîte à outils](#1-ce-que-fait-la-boîte-à-outils)
2. [Prérequis](#2-prérequis)
3. [Installation](#3-installation) — [compatibilité des versions de Windows](#3-bis-compatibilité-des-versions-de-windows)
4. [Premier lancement](#4-premier-lancement)
5. [Le menu](#5-le-menu)
6. [L'aide intégrée](#6-laide-intégrée)
7. [Les règles communes à toutes les commandes](#7-les-règles-communes-à-toutes-les-commandes)
8. [Les commandes par thème](#8-les-commandes-par-thème)
9. [Recettes de dépannage](#9-recettes-de-dépannage)
10. [Configuration](#10-configuration)
11. [Journal et rapports](#11-journal-et-rapports)
12. [Droits nécessaires](#12-droits-nécessaires)
13. [Automatiser](#13-automatiser)
14. [Déployer dans une équipe](#14-déployer-dans-une-équipe)
15. [Questions fréquentes et problèmes connus](#15-questions-fréquentes-et-problèmes-connus)
16. [Structure du projet et contribution](#16-structure-du-projet-et-contribution)

Référence complète de chaque commande (syntaxe et exemples) : **[docs/Commandes.md](docs/Commandes.md)**.
Historique des versions : **[CHANGELOG.md](CHANGELOG.md)**.

---

## 1. Ce que fait la boîte à outils

| Thème | Exemples de questions auxquelles elle répond |
|---|---|
| **Compatibilité** | Que peut-on faire sur ce vieux serveur ? Le poste du technicien est-il bien équipé ? |
| **Poste : inventaire** | Quel modèle, quel numéro de série, quelle version de Windows, combien de place, quels logiciels ? |
| **Poste : diagnostic** | Pourquoi c'est lent ? Pourquoi il a redémarré ? Qu'est-ce qui plante ? Les mises à jour passent-elles ? |
| **Poste : réparation** | Débloquer l'impression, redémarrer un service, nettoyer le disque, réparer Windows Update, désinstaller un logiciel |
| **Réseau** | Où ça coince : câble, DHCP, DNS, contrôleur de domaine, heure, proxy, Internet, Wi-Fi ? |
| **Profils et applications** | Profil temporaire, profil corrompu, cache Teams/Outlook, OneDrive bloqué, Office à réparer |
| **Stratégies de groupe** | Forcer les GPO, savoir lesquelles s'appliquent et pourquoi une autre ne s'applique pas |
| **Travail à distance** | Prendre la main, allumer un poste, copier des fichiers ou lancer un script sur tout un parc |
| **AD : comptes** | Rechercher, diagnostiquer, déverrouiller, réinitialiser, trouver l'origine des verrouillages |
| **AD : arrivées et départs** | Créer des comptes selon les règles maison, en masse depuis un CSV, gérer les départs (réversibles) |
| **AD : groupes et ordinateurs** | Qui est dans ce groupe ? Pourquoi lui et pas elle ? Où est ce poste ? Quelles versions de Windows ? |
| **AD : audit** | Mots de passe qui expirent, comptes inactifs, rapport de santé de l'annuaire |
| **Sécurité et accès** | Mot de passe LAPS, clé BitLocker, « pourquoi n'a-t-il pas accès à ce dossier ? » |

---

## 2. Prérequis

| Besoin | Pour quoi | Comment |
|---|---|---|
| Windows PowerShell 5.1 | Tout | Présent sur Windows 10/11 et Server 2016+ |
| Console administrateur | La plupart des actions sur les postes | Clic droit sur le Terminal › *Exécuter en tant qu'administrateur* |
| WinRM sur les postes cibles | Toutes les commandes avec `-ComputerName` | GPO, ou `Enable-PSRemoting -Force` sur le poste |
| RSAT « Outils AD DS » | Commandes AD | `Add-WindowsCapability -Online -Name 'Rsat.ActiveDirectory.DS-LDS.Tools~~~~0.0.1.0'` |
| Console GPMC (facultatif) | `Invoke-TTGpUpdate` pour les utilisateurs connectés | `Add-WindowsCapability -Online -Name 'Rsat.GroupPolicy.Management.Tools~~~~0.0.1.0'` |

> Sur un poste géré par WSUS sans accès à Windows Update, l'installation des RSAT échoue souvent (erreur `0x800f0954`) : utilisez une source de fonctionnalités à la demande, ou travaillez depuis un serveur d'administration.

---

## 3. Installation

### Option A : installation sur le poste du technicien (recommandée)

```powershell
# Depuis le dossier du projet (téléchargé ou cloné)
.\Install-TechToolbox.ps1                                   # pour vous seul
.\Install-TechToolbox.ps1 -Scope AllUsers -WithConfig -Shortcut   # pour tous, console admin
```

| Paramètre | Effet |
|---|---|
| `-Scope CurrentUser` | `Documents\WindowsPowerShell\Modules` (pas besoin d'être admin) |
| `-Scope AllUsers` | `C:\Program Files\WindowsPowerShell\Modules` |
| `-WithConfig` | Crée `%ProgramData%\TechToolbox\TechToolbox.config.psd1` à personnaliser |
| `-Shortcut` | Raccourci « TechToolbox » sur le Bureau, lancé en administrateur |

### Option B : sans installation

Double-cliquez sur **`Lancer-TechToolbox.cmd`** : le menu s'ouvre en administrateur, directement depuis le dossier (clé USB, partage réseau).

### Option C : depuis Git

```powershell
git clone https://github.com/ChuisJu/toolbox_windows.git
cd toolbox_windows
.\Install-TechToolbox.ps1
```

### Mettre à jour

Relancez `Install-TechToolbox.ps1` : l'ancienne version est remplacée, votre configuration (`%ProgramData%`) est conservée.

> **Stratégie d'exécution** : si les scripts sont bloqués, `Set-ExecutionPolicy RemoteSigned -Scope CurrentUser`. L'installeur débloque les fichiers téléchargés (`Unblock-File`).

---

## 3 bis. Compatibilité des versions de Windows

La boîte à outils détecte la version de Windows et de PowerShell **sur chaque poste cible** et choisit automatiquement la bonne méthode : commande moderne si elle existe, sinon équivalent WMI ou outil natif. Aucun paramètre à changer.

```powershell
Test-TTCompatibility -ComputerName PC07, SRV-OLD01      # que peut-on faire sur ces postes ?
Test-TTCompatibility -Self                              # le poste du technicien est-il bien équipé ?
Get-ADComputer -Filter * | Test-TTCompatibility | Where-Object Niveau -ne 'Complet'
```

### Postes cibles

| Système | PowerShell d'origine | Niveau | Remarques |
|---|---|---|---|
| Windows 11 (21H2 à 25H2) | 5.1 | **Complet** | |
| Windows 10 (1507 à 22H2) | 5.1 | **Complet** | Fin de support Microsoft le 14/10/2025 (signalé dans les inventaires) |
| Windows Server 2016 / 2019 / 2022 / 2025 | 5.1 | **Complet** | Server Core compris |
| Windows 8.1 / Server 2012 R2 | 4.0 | **Complet** | WMF 5.1 recommandé ; hors support |
| Windows 8 / Server 2012 | 3.0 | **Dégradé** | Installer WMF 5.1 pour le niveau complet |
| Windows 7 SP1 / Server 2008 R2 | 2.0 | **Non supporté** tel quel | Avec **WMF 5.1** (ou 3.0+) : **Dégradé** |
| Windows Vista / Server 2008 et antérieurs | 1.0 / 2.0 | Non supporté | |

**Niveau dégradé** : toutes les commandes fonctionnent, avec ces équivalents automatiques :

| Information | Méthode moderne (Windows 8.1 / 2012 R2+) | Repli automatique |
|---|---|---|
| Réseau (IP, passerelle, DNS, MAC) | `Get-NetIPConfiguration` | `Win32_NetworkAdapterConfiguration` |
| Disques | `Get-Volume` | `Win32_LogicalDisk` |
| Imprimantes, ports, travaux | `Get-Printer`, `Get-PrinterPort` | `Win32_Printer`, `Win32_TCPIPPrinterPort`, `Win32_PrintJob` |
| BitLocker | `Get-BitLockerVolume` | `Win32_EncryptableVolume` |
| Antivirus | `Get-MpComputerStatus` (Defender) | Centre de sécurité (`SecurityCenter2`), tout antivirus |
| Résolution DNS, contrôleurs de domaine | `Resolve-DnsName` | .NET, `nltest /dsgetdc` |
| Processus d'un utilisateur | `Get-Process -IncludeUserName` | `Win32_Process.GetOwner()` |
| Administrateurs locaux | `Get-LocalGroupMember` | ADSI (`WinNT://`) |
| Corbeille | `Clear-RecycleBin` | Purge de `$Recycle.Bin` |
| Tâches planifiées au démarrage | `Get-ScheduledTask` | Non analysées (signalé) |

**Selon l'édition** : sur les éditions Famille, `quser` et `msg` n'existent pas (seul l'utilisateur de la console est visible, pas de message). Sur Server Core, la grille graphique est remplacée par un tableau avec sélection par numéros.

### Poste du technicien

| Système / PowerShell | Statut |
|---|---|
| Windows 10 / 11, Server 2016+ avec **Windows PowerShell 5.1** | **Recommandé** : tout fonctionne |
| PowerShell 7.x | Fonctionne ; le module AD passe par une session de compatibilité et `Test-ComputerSecureChannel` n'existe pas (le diagnostic réseau le signale) |
| Windows 7 / 8.1 comme poste du technicien | Non recommandé (RSAT et modules récents indisponibles) |

Différences 5.1 / 7 gérées automatiquement :

| Sujet | Windows PowerShell 5.1 | PowerShell 7 | Ce que fait le module |
|---|---|---|---|
| `Export-Csv -Encoding UTF8` | UTF-8 avec BOM | UTF-8 **sans** BOM (accents cassés dans Excel) | Toujours UTF-8 avec BOM |
| `Import-Csv -Encoding Default` | ANSI | UTF-8 | « Default » / « ANSI » = vraie page de code ANSI dans les deux versions |
| `Out-GridView` | Présent (hors Server Core) | Présent sous Windows | Repli texte si absent |
| Module ActiveDirectory | Natif | Session de compatibilité | Fonctionne ; 5.1 conseillé |

### Active Directory

| Élément | Exigence |
|---|---|
| Niveau fonctionnel | Windows Server 2008 R2 ou supérieur (attribut `msDS-UserPasswordExpiryTimeComputed`) |
| Windows LAPS | Schéma étendu (Server 2019+ à jour, ou mise à jour du schéma) ; sinon LAPS historique |
| Sauvegarde BitLocker dans l'AD | GPO « Stocker les informations de récupération BitLocker dans AD DS » |
| Corbeille AD | Facultative (non utilisée par le module, utile en cas de suppression) |

---

## 4. Premier lancement

```powershell
Import-Module TechToolbox
New-TTConfigFile -Open      # 1. créer et adapter la configuration de votre organisation
Get-TTConfig -Source        # 2. vérifier le fichier pris en compte
Test-TTNetwork              # 3. premier test, sur votre poste
tt                          # 4. le menu
```

Sans configuration, le module fonctionne avec des valeurs par défaut prudentes (comptes créés dans `CN=Users`, seuils standards).

---

## 5. Le menu

`tt` (ou `Start-TechToolbox`) affiche toutes les actions par catégorie. Tapez le numéro, le menu pose les questions (poste, login…), propose une **simulation** avant chaque action risquée et affiche le résultat.

```
======================================================================
 Boîte à outils du technicien  -  Client A - Siège
 CORP\jdubois sur PC-TECH01   Admin : oui   AD : oui
======================================================================

 POSTE
     1. Fiche du poste (local ou distant)       2. Espace disque
     ...
 DÉPANNAGE
    10. Diagnostic réseau (ce poste)           11. Réparer le réseau (ce poste)
     ...
 ACTIVE DIRECTORY
    20. Rechercher un utilisateur              21. Fiche et diagnostic d'un compte
     ...

   H. Aide   ?n. Aide de l'action n   R. Recettes de dépannage   G. Résultat en grille   E. Export CSV   L. Journal   C. Config   Q. Quitter
```

| Touche | Effet |
|---|---|
| `1` à `75` | Lance l'action |
| `H` | Aide : commandes par thème |
| `?12` | Aide détaillée de l'action 12 (paramètres, exemples) |
| `R` | Recettes de dépannage par symptôme |
| `G` | Affiche le dernier résultat dans une grille filtrable |
| `E` | Exporte le dernier résultat en CSV (Excel) |
| `L` | Journal des actions des 7 derniers jours |
| `C` | Fichier de configuration, dossiers des journaux et rapports |
| `Q` | Quitter (le transcript de la session est enregistré) |

Pour viser un ou plusieurs postes : répondez `PC07` ou `PC07, PC08, PC09`. Entrée seule = le poste local.
La catégorie Active Directory n'apparaît que si le module AD est disponible (réglable avec `Menu.ShowAD`).

---

## 6. L'aide intégrée

| Commande | Ce qu'elle affiche |
|---|---|
| `Get-TTHelp` | Toutes les commandes par thème, avec une ligne d'explication |
| `Get-TTHelp -Topic Réseau` | Un seul thème |
| `Get-TTHelp -Search imprimante` | Les commandes qui parlent d'imprimante (vocabulaire utilisateur compris : « lent », « bloqué », « disque plein »…) |
| `Get-TTHelp -Recipes` | Les recettes : symptôme → commandes dans l'ordre |
| `Get-TTHelp Get-TTUser` | Aide détaillée d'une commande (`-Full` pour tout) |
| `Get-Help Get-TTUser -Examples` | Exemples prêts à copier (aide PowerShell standard) |
| `Get-Help about_TechToolbox` | Principes, configuration, droits, pièges connus |

---

## 7. Les règles communes à toutes les commandes

| Règle | Détail |
|---|---|
| **Préfixe `TT`** | Toutes les commandes s'appellent `Verbe-TTNom` : `Get-Command -Module TechToolbox` les liste |
| **`-ComputerName`** | Un ou plusieurs postes, traités **en parallèle** (32 par défaut) via WinRM. Absent = poste local |
| **Pipeline** | `Get-ADComputer -Filter * -SearchBase 'OU=Lyon,…' \| Get-TTComputerReport` |
| **`-Credential`** | Un autre compte pour les postes distants : `-Credential (Get-Credential)` |
| **`-WhatIf`** | Simulation : montre ce qui serait fait, sans rien faire. Disponible sur **toutes** les commandes qui modifient quelque chose |
| **`-Confirm`** | Confirmation à chaque action. Les actions lourdes (redémarrage, départ, réinitialisation de profil, Windows Update) la demandent d'office ; `-Confirm:$false` pour les scripts |
| **Postes injoignables** | Signalés en avertissement et dans le journal, sans bloquer les autres |
| **Colonne `Resultat`** | `OK` / `AVERT` / `KO` quand un état est évalué ; colorée dans les rapports HTML |
| **Colonne `Alertes`** | Synthèse des anomalies d'un poste (disque, uptime, BitLocker, Defender…) |
| **Colonne `ComputerName`** | Toujours présente : on sait de quel poste vient chaque ligne |

```powershell
# Exemples de combinaisons
Get-TTDiskSpace -ComputerName (Get-Content .\postes.txt) | Where-Object Resultat -ne 'OK'
Get-TTComputerReport -ComputerName PC07, PC08 | Out-GridView
Get-TTUser marie.dupont | Format-List
Clear-TTTempFile -ComputerName PC07 -WhatIf
```

---

## 8. Les commandes par thème

La référence complète (syntaxe, exemples) est dans **[docs/Commandes.md](docs/Commandes.md)**. Résumé :

### Poste : inventaire

| Commande | Rôle |
|---|---|
| `Get-TTComputerReport [-Html]` | Fiche complète : modèle, n° de série, version (24H2…), RAM, disque, IP, MAC, utilisateur, uptime, reboot en attente, dernier correctif, BitLocker, Defender, **alertes** |
| `Get-TTDiskSpace` | Espace libre de chaque disque, état OK / AVERT / KO selon les seuils |
| `Get-TTInstalledSoftware -Name '*Office*'` | Logiciels 64/32 bits et installés par utilisateur, sans `Win32_Product` |
| `Get-TTBatteryHealth` | Usure de la batterie (capacité actuelle / d'origine), cycles |
| `Get-TTCertificate -Days 30` | Certificats expirés ou qui expirent bientôt |
| `Invoke-TTFleetReport -Path postes.txt` / `-SearchBase 'OU=Postes'` | Inventaire d'un parc → rapport HTML + CSV, postes en alerte, injoignables |

### Poste : diagnostic

| Commande | Rôle |
|---|---|
| `Get-TTPerformance` | CPU, RAM, disque et les 5 processus les plus gourmands |
| `Get-TTRestartHistory -Days 30` | Arrêts et redémarrages expliqués : qui, pourquoi, propre ou brutal |
| `Get-TTAppCrash -Days 7` | Plantages et blocages regroupés par application |
| `Search-TTEvent -Keyword disque -Hours 48` | Recherche dans les journaux d'événements |
| `Test-TTPendingReboot` | Redémarrage en attente et sa cause |
| `Get-TTUpdateStatus` | Dernière installation, mises à jour en attente, échecs, serveur WSUS |
| `Get-TTStartupItem` | Ce qui se lance au démarrage (registre, dossiers, tâches) |
| `Get-TTLoggedOnUser` | Sessions ouvertes (console et RDP) |
| `Get-TTLocalAdmin` | Administrateurs locaux, comparés à la liste autorisée |

### Poste : réparation

| Commande | Rôle |
|---|---|
| `Repair-TTPrintSpooler` | Purge la file d'impression et redémarre le spouleur |
| `Get-TTPrinterStatus` | État des imprimantes, travaux en attente, joignabilité de l'imprimante |
| `Restart-TTService -Name Spooler` | Redémarre un ou plusieurs services |
| `Clear-TTTempFile [-IncludeUpdateCache] [-IncludeRecycleBin]` | Nettoyage ; `-WhatIf` donne l'espace récupérable |
| `Reset-TTWindowsUpdate` | Réinitialise les composants Windows Update (dossiers renommés, pas supprimés) |
| `Sync-TTTime` | Resynchronise l'heure (Kerberos échoue au-delà de 5 min d'écart) |
| `Uninstall-TTSoftware -Name '*Reader*'` | Désinstallation silencieuse (MSI ou programme compatible) |
| `Restart-TTComputer -DelayMinutes 10` | Redémarrage avec préavis visible par l'utilisateur |
| `Stop-TTRestart` | Annule un redémarrage programmé |
| `Send-TTUserMessage -Message '…'` | Message affiché à l'utilisateur |

### Réseau

| Commande | Rôle |
|---|---|
| `Test-TTNetwork [-Html]` | Diagnostic en 7 étapes : carte, IP/DHCP, passerelle, DNS, contrôleurs de domaine, ports, canal sécurisé, heure, proxy, Internet, applications métier |
| `Repair-TTNetwork -Level Light\|Full` | Cache DNS, DHCP ; `Full` ajoute Winsock et TCP/IP (redémarrage requis) |
| `Get-TTWifiInfo` | Réseau, point d'accès, signal, canal, bande, débits |
| `Get-TTMappedDrive` | Lecteurs réseau de chaque utilisateur connecté |

### Profils et applications

| Commande | Rôle |
|---|---|
| `Get-TTUserProfile [-Size]` | Profils : chargé, dernière utilisation, **profil temporaire, clé .bak, dossier orphelin** |
| `Reset-TTUserProfile -UserName login` | Profil corrompu : nouveau profil à la prochaine connexion, ancien conservé (`.old_date`) |
| `Clear-TTAppCache -App Teams,Outlook,Edge,Chrome -UserName login` | Ferme l'application pour cet utilisateur seulement et vide son cache ; `-RebuildOst` pour Outlook |
| `Reset-TTOneDrive` | `onedrive.exe /reset` puis relance (dans la session de l'utilisateur) |
| `Repair-TTOffice -Type Quick\|Online` | Réparation de Microsoft 365 Apps |

### Stratégies de groupe

| Commande | Rôle |
|---|---|
| `Invoke-TTGpUpdate` | Force les GPO (ordinateur ; utilisateurs connectés si la GPMC est installée) |
| `Get-TTGpResult [-UserName DOM\login] [-IncludeEvents]` | GPO appliquées ou refusées **et pourquoi** : droits, filtre WMI, lien désactivé, GPO vide |

### Travail à distance

| Commande | Rôle |
|---|---|
| `Connect-TTRemote PC07 -Mode Rdp\|Assistance\|Explorer\|Gestion\|Journaux\|Services` | Ouvre l'outil graphique adapté vers le poste |
| `Send-TTWakeOnLan -MacAddress 00-1A-…` | Allume un poste (accepte un inventaire en entrée) |
| `Copy-TTFileToComputer -Path … -Destination … -ComputerName …` | Copie vers plusieurs postes, sans partage administratif |
| `Invoke-TTScript -Path script.ps1 -ComputerName … -Report` | Lance un script sur un parc, avec empreinte SHA256 journalisée et rapport CSV |

### Active Directory : comptes

| Commande | Rôle |
|---|---|
| `Find-TTUser dup` | Recherche par nom, prénom, login, mail ou téléphone |
| `Get-TTUser login` | Fiche de support et **diagnostic** : désactivé, verrouillé, mot de passe expiré, compte expiré… |
| `Unlock-TTUser login` / `Unlock-TTUser -All -Select` | Déverrouillage (un compte, ou choix dans la liste) |
| `Reset-TTUserPassword login -ToClipboard` | Mot de passe généré, changement imposé, déverrouillage |
| `Find-TTLockoutSource login` | Poste à l'origine des verrouillages (événement 4740 du PDC) |

### Active Directory : arrivées et départs

| Commande | Rôle |
|---|---|
| `New-TTUser -Prenom -Nom -Service [-Modele login]` | Création selon les règles : login sans accent et unique, OU, UPN, groupes du service, mot de passe généré |
| `Import-TTUser -Path arrivees.csv` | Création en masse, colonnes configurables, rapport CSV |
| `Copy-TTUserGroup -Source -Target [-Mode Mirror]` | « Les mêmes droits que » |
| `Disable-TTUser login -Reason '…'` | Départ : sauvegarde JSON, désactivation, mot de passe brouillé, groupes retirés, déplacement |
| `Restore-TTUser login` | Retour du collaborateur : tout est remis depuis la sauvegarde |

### Active Directory : groupes et ordinateurs

| Commande | Rôle |
|---|---|
| `Get-TTGroupMember GRP_Compta -Recursive` | Membres (imbrications comprises), état, service, dernière connexion |
| `Compare-TTUserGroup login1 login2 -Recursive` | Groupes communs et différences entre deux comptes |
| `Get-TTEmptyGroup` | Groupes vides |
| `Find-TTComputer dupont -ResolveIP` | Retrouve un poste par nom, description ou responsable |
| `Get-TTOSReport [-Detail]` | Répartition des versions de Windows, postes à mettre à jour |

### Active Directory : audit

| Commande | Rôle |
|---|---|
| `Get-TTPasswordExpiry -Days 14` | Mots de passe qui expirent |
| `Get-TTStaleAccount -Type User\|Computer [-Disable]` | Comptes inactifs (et désactivation avec `-WhatIf`) |
| `Get-TTADReport` | Rapport HTML : verrouillés, expirations, inactifs, désactivés, mots de passe sans expiration, stratégie |

### Sécurité et accès

| Commande | Rôle |
|---|---|
| `Get-TTLapsPassword PC07 -ToClipboard` | Mot de passe administrateur local (Windows LAPS ou LAPS historique) |
| `Get-TTBitLockerKey PC07 -KeyId 4A1B2C3D` | Clé de récupération BitLocker sauvegardée dans l'AD |
| `Test-TTFolderAccess -Path \\srv\partage\dossier -Identity login` | Droits NTFS + partage, groupes imbriqués compris, refus prioritaires, **explication** |

### Module

| Commande | Rôle |
|---|---|
| `Start-TechToolbox` (`tt`) | Menu interactif |
| `Get-TTHelp` | Aide intégrée |
| `Test-TTCompatibility [-Self]` | Versions de Windows / PowerShell des postes et niveau de fonctionnement |
| `Get-TTConfig`, `Set-TTConfig`, `New-TTConfigFile` | Configuration |
| `Get-TTLog` | Journal des actions |
| `New-TTPassword` | Mot de passe aléatoire robuste |
| `ConvertTo-TTLogin` | Login normalisé selon les règles de l'organisation |

---

## 9. Recettes de dépannage

Également disponibles avec `Get-TTHelp -Recipes` et la touche `R` du menu.

<details>
<summary><b>Un utilisateur ne peut plus ouvrir de session</b></summary>

```powershell
Get-TTUser marie.dupont                            # désactivé ? verrouillé ? mot de passe expiré ?
Reset-TTUserPassword marie.dupont -ToClipboard     # déverrouille et réinitialise
Find-TTLockoutSource marie.dupont -Hours 48        # verrouillages à répétition : quel poste ?
Test-TTNetwork                                     # sur le poste : relation d'approbation, heure, DNS
Get-TTUserProfile -ComputerName PC07               # profil temporaire ?
```
</details>

<details>
<summary><b>Le poste est lent</b></summary>

```powershell
Get-TTPerformance -ComputerName PC07               # qui consomme ?
Get-TTComputerReport -ComputerName PC07            # uptime, disque, redémarrage en attente
Get-TTStartupItem -ComputerName PC07               # ce qui se lance au démarrage
Clear-TTTempFile -ComputerName PC07 -WhatIf        # place récupérable
Restart-TTComputer -ComputerName PC07 -DelayMinutes 10
```
</details>

<details>
<summary><b>L'imprimante n'imprime plus</b></summary>

```powershell
Get-TTPrinterStatus -ComputerName PC07
Repair-TTPrintSpooler -ComputerName PC07
Search-TTEvent -ComputerName PC07 -LogName 'Microsoft-Windows-PrintService/Admin' -Hours 24
```
</details>

<details>
<summary><b>Pas d'accès à un dossier partagé</b></summary>

```powershell
Test-TTFolderAccess -Path \\srv\Compta -Identity marie.dupont
Compare-TTUserGroup marie.dupont paul.martin -Recursive
Copy-TTUserGroup -Source paul.martin -Target marie.dupont -WhatIf
Get-TTMappedDrive -ComputerName PC07
```
Après un ajout de groupe, l'utilisateur doit **fermer et rouvrir sa session**.
</details>

<details>
<summary><b>Internet ou une application ne répond pas</b></summary>

```powershell
Test-TTNetwork -Html
Get-TTWifiInfo
Repair-TTNetwork
```
</details>

<details>
<summary><b>Teams, Outlook ou OneDrive se comportent mal</b></summary>

```powershell
Clear-TTAppCache -App Teams -UserName marie.dupont -ComputerName PC07
Clear-TTAppCache -App Outlook -UserName marie.dupont -RebuildOst -WhatIf
Repair-TTOffice -ComputerName PC07
Reset-TTOneDrive                                   # dans la session de l'utilisateur
```
</details>

<details>
<summary><b>Une GPO ne s'applique pas</b></summary>

```powershell
Invoke-TTGpUpdate -ComputerName PC07
Get-TTGpResult -ComputerName PC07 -UserName CORP\marie.dupont -IncludeEvents
```
</details>

<details>
<summary><b>Arrivée et départ d'un collaborateur</b></summary>

```powershell
New-TTUser -Prenom Léa -Nom Garnier -Service Comptabilite -Modele paul.martin -WhatIf
Import-TTUser -Path .\arrivees.csv -WhatIf
Disable-TTUser lucas.petit -Reason 'Fin de contrat'
Restore-TTUser lucas.petit                         # s'il revient
```
</details>

<details>
<summary><b>Écran BitLocker, mot de passe administrateur local</b></summary>

```powershell
Get-TTBitLockerKey PC07 -KeyId 4A1B2C3D
Get-TTLapsPassword PC07 -ToClipboard
```
</details>

<details>
<summary><b>Revue hebdomadaire du parc</b></summary>

```powershell
Get-TTADReport
Invoke-TTFleetReport -SearchBase 'OU=Postes'
Get-TTOSReport
Get-TTCertificate -ComputerName SRV-WEB01 -Days 30
```
</details>

---

## 10. Configuration

### Où est lue la configuration ?

Le premier fichier trouvé est **fusionné** avec les valeurs par défaut : votre fichier ne contient que ce qui change.

| Ordre | Emplacement | Usage |
|---|---|---|
| 1 | `Set-TTConfig -Path …` | Changer de client pendant la session |
| 2 | Variable d'environnement `TECHTOOLBOX_CONFIG` | Un fichier commun sur un partage pour toute l'équipe |
| 3 | `%ProgramData%\TechToolbox\TechToolbox.config.psd1` | Configuration du poste |
| — | `TechToolbox\Config\TechToolbox.config.psd1` | Valeurs par défaut (ne pas modifier) |

```powershell
New-TTConfigFile -Open                               # crée le fichier de l'organisation
Get-TTConfig -Source                                 # quel fichier est actif ?
(Get-TTConfig).AD                                    # valeurs effectives
Set-TTConfig -Path \\srv\it$\TechToolbox\ClientB.psd1   # changer de client
Set-TTConfig -Reset                                  # revenir à l'ordre normal
```

### Exemple

```powershell
@{
    Organisation = 'Client A - Siège'
    ReportPath   = '\\srv-fichiers\it$\Rapports'
    LogPath      = '\\srv-fichiers\it$\Journaux'          # journal commun à l'équipe

    Network = @{
        ExtraTargets = @(
            @{ Name = 'ERP'; Host = 'srv-erp.clienta.local'; Port = 443 }
        )
    }
    LocalAdmin = @{ Allowed = @('Administrateur', 'Admins du domaine', 'GRP_Support_Postes') }

    AD = @{
        UserOU           = 'OU=Utilisateurs,OU=Siege'     # relatif au domaine
        DisabledUserOU   = 'OU=Desactives,OU=Siege'
        LoginFormat      = '{p}{nom}'                     # mdupont
        DefaultGroups    = @('GRP_Tous')
        DepartmentGroups = @{ 'Comptabilite' = @('GRP_Compta'); 'RH' = @('GRP_RH') }
    }
    Import = @{ Encoding = 'Default' }                    # CSV Excel (ANSI)
}
```

Un exemple complet est fourni : `TechToolbox\Templates\Exemple-Client.config.psd1`.

### Toutes les clés

| Clé | Défaut | Rôle |
|---|---|---|
| `Organisation` | `Mon organisation` | Affiché dans le menu et les rapports |
| `LogPath` | `%ProgramData%\TechToolbox\Logs` | Journal des actions (un fichier par mois) |
| `LogRetentionDays` | `180` | Purge automatique des anciens journaux |
| `ReportPath` | `%USERPROFILE%\Documents\TechToolbox\Rapports` | Rapports HTML/CSV, sauvegardes des départs |
| `UseTranscript` | `$true` | Transcript complet de chaque session du menu |
| `Remote.ThrottleLimit` | `32` | Postes traités en parallèle |
| `Remote.PingBeforeRun` | `$true` | Écarte rapidement les postes éteints |
| `Thresholds.DiskFreePercentWarning` / `Critical` | `15` / `5` | Seuils d'espace disque |
| `Thresholds.UptimeDaysWarning` | `7` | Alerte « pas redémarré depuis » |
| `Thresholds.DefenderSignatureDays` | `3` | Âge maximal des signatures antivirus |
| `Thresholds.TempFileAgeDays` | `7` | Âge minimal des fichiers temporaires supprimés |
| `Thresholds.PasswordExpiryDays` | `7` | Alerte « mot de passe expire bientôt » |
| `Network.InternetTargets` | `www.microsoft.com` | Testés sur le port 443 |
| `Network.DnsTestName` | `www.microsoft.com` | Nom résolu pour tester le DNS |
| `Network.DomainPorts` | `53, 88, 389, 445, 3268` | Ports testés vers le contrôleur de domaine |
| `Network.MaxTimeOffsetSeconds` | `120` | Décalage horaire toléré |
| `Network.ExtraTargets` | vide | Applications métier : `@{ Name; Host; Port }` |
| `OS.MinimumClientBuild` | `26100` | En dessous : poste « à mettre à jour » (à tenir à jour) |
| `OS.BuildNames` | 19045…26200 | Correspondance build → version |
| `LocalAdmin.Allowed` | Administrateur, Admins du domaine, support* | Administrateurs locaux autorisés (jokers) |
| `AD.UserOU` | `CN=Users` | OU des nouveaux comptes |
| `AD.DisabledUserOU` | `CN=Users` | OU des comptes partis |
| `AD.SearchBase` | vide (domaine) | Limite des recherches et rapports |
| `AD.UpnSuffix` | vide (domaine DNS) | Suffixe des UPN |
| `AD.LoginFormat` | `{prenom}.{nom}` | Jetons `{prenom}` `{nom}` `{p}` `{n}` |
| `AD.LoginMaxLength` | `20` | Limite du sAMAccountName |
| `AD.DisplayNameFormat` | `{Prenom} {NOM}` | Nom affiché |
| `AD.DefaultGroups` | vide | Groupes de tous les nouveaux comptes |
| `AD.DepartmentGroups` | vide | Groupes par service |
| `AD.InactiveDays` | `90` | Seuil d'inactivité |
| `AD.StaleExclude` | krbtgt, Administrateur… | Comptes jamais signalés inactifs |
| `AD.Departure.*` | tout activé | Étapes de la procédure de départ |
| `Password.*` | 14 caractères | Longueur et jeux de caractères des mots de passe générés |
| `Import.Delimiter` / `Encoding` | `;` / `UTF8` | Lecture des CSV |
| `Import.ColumnMap` | Prenom, Nom, Service… | Correspondance avec les colonnes de **votre** fichier |
| `Menu.Title` | `Boîte à outils du technicien` | Titre du menu |
| `Menu.ShowAD` | `Auto` | `Auto`, `Always`, `Never` |

---

## 11. Journal et rapports

**Journal** : chaque action écrit une ligne dans `LogPath\TechToolbox_AAAA-MM.log` :

```
2026-12-04 10:32:38;Action;CORP\jdubois;PC-TECH01;Reset-TTUserPassword;julie.bernard;Mot de passe réinitialisé (changement imposé : True)
```

```powershell
Get-TTLog -Days 7 -Level Action | Out-GridView     # qui a fait quoi cette semaine
Get-TTLog -Target julie.bernard                     # historique d'un compte ou d'un poste
Get-TTLog -User jdubois                             # actions d'un technicien
```

Les **mots de passe, clés BitLocker et mots de passe LAPS ne sont jamais écrits** : seule leur consultation est tracée.
Placez `LogPath` sur un partage pour centraliser le journal de toute l'équipe.

**Rapports** : `-Html` (ou les commandes de rapport) produisent dans `ReportPath` un fichier HTML autonome (lignes en anomalie colorées) et un CSV par section, ouvrable dans Excel.

**Sauvegardes** : les procédures de départ sont sauvegardées en JSON dans `ReportPath\Departs` (utilisées par `Restore-TTUser`) ; les réinitialisations de profil, dans `C:\ProgramData\TechToolbox\Backup` du poste.

---

## 12. Droits nécessaires

| Action | Droits |
|---|---|
| Lecture sur le poste local | Utilisateur (certaines informations : administrateur) |
| Actions sur un poste (réparation, nettoyage, services) | Administrateur du poste, console élevée |
| Postes distants | Administrateur des postes + WinRM |
| Lecture AD | Utilisateur du domaine |
| Déverrouillage, mot de passe, création, groupes | Délégation sur les OU concernées |
| `Get-TTLapsPassword` | Droit de lecture du mot de passe LAPS sur l'OU |
| `Get-TTBitLockerKey` | Lecture de `msFVE-RecoveryInformation` |
| `Find-TTLockoutSource` | Lecture du journal Sécurité du PDC (`Lecteurs des journaux d'événements`) |
| `Test-TTFolderAccess` | Lecture des ACL du dossier ; WinRM vers le serveur de fichiers pour le partage |
| `Invoke-TTGpUpdate` (utilisateurs) | GPMC + règles de pare-feu « Gestion à distance des tâches planifiées » |

---

## 13. Automatiser

Toutes les commandes s'utilisent en script, sans le menu :

```powershell
# Rapport AD chaque lundi à 7 h
$a = New-ScheduledTaskAction -Execute powershell.exe `
     -Argument '-NoProfile -ExecutionPolicy Bypass -Command "Import-Module TechToolbox; Get-TTADReport -NoOpen"'
$t = New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At 7am
Register-ScheduledTask 'TechToolbox - Rapport AD' -Action $a -Trigger $t -User 'CORP\svc-rapports' -Password (Read-Host 'Mot de passe')

# Postes d'une agence en alerte
Get-ADComputer -Filter * -SearchBase 'OU=Lyon,OU=Postes,DC=corp,DC=local' |
    Get-TTComputerReport | Where-Object Alertes | Select-Object ComputerName, Utilisateur, Alertes

# Arrivées de lundi
Import-TTUser -Path \\srv\rh$\arrivees.csv -WhatIf
Import-TTUser -Path \\srv\rh$\arrivees.csv -IncludePassword

# Allumer les postes d'une salle à partir du dernier inventaire
Import-Csv .\Parc_Inventaire_complet.csv -Delimiter ';' | Where-Object ComputerName -like 'SALLE2-*' | Send-TTWakeOnLan
```

---

## 14. Déployer dans une équipe

1. Déposez le projet sur un partage en lecture (`\\srv\it$\TechToolbox`).
2. Créez le fichier de configuration commun sur ce partage, et définissez `TECHTOOLBOX_CONFIG` pour les techniciens (GPO › Préférences › Environnement).
3. Placez `LogPath` et `ReportPath` sur un partage en écriture pour les techniciens.
4. Chaque technicien lance `\\srv\it$\TechToolbox\Install-TechToolbox.ps1 -Shortcut`, ou utilise `Lancer-TechToolbox.cmd` sans installation.
5. Activez WinRM sur les postes par GPO (service WinRM automatique, écouteur, règle de pare-feu limitée au réseau d'administration).

---

## 15. Questions fréquentes et problèmes connus

<details>
<summary><b>« Échec sur PC07 : WinRM cannot complete the operation »</b></summary>

WinRM n'est pas actif ou le pare-feu bloque le port 5985. Sur le poste : `Enable-PSRemoting -Force`. Si une carte réseau est en profil Public : `Enable-PSRemoting -SkipNetworkProfileCheck -Force`, ou corriger le profil. Test : `Test-WSMan PC07`.
</details>

<details>
<summary><b>Les accents sont remplacés par « Ã© » ou « ? »</b></summary>

Windows PowerShell 5.1 lit un fichier `.ps1` sans BOM en ANSI. Tous les fichiers du projet sont en **UTF-8 avec BOM** : gardez cet encodage si vous les modifiez (VS Code : cliquez sur l'encodage dans la barre d'état › *Enregistrer avec l'encodage* › *UTF-8 with BOM*). Pour les CSV : « CSV UTF-8 » → `-Encoding UTF8` ; « CSV (séparateur : point-virgule) » d'Excel → `-Encoding Default`.
</details>

<details>
<summary><b>Une commande à distance ne peut pas ouvrir un partage réseau</b></summary>

C'est le « double saut » : vos identifiants ne sont pas retransmis par le poste distant. Copiez les fichiers depuis votre poste (`Copy-TTFileToComputer`).
</details>

<details>
<summary><b>LastLogonDate ne correspond pas à la réalité</b></summary>

Cet attribut n'est répliqué que s'il a plus de 9 à 14 jours : il est fiable pour détecter des comptes inactifs depuis des semaines, pas pour savoir si l'utilisateur s'est connecté hier.
</details>

<details>
<summary><b>J'ai ajouté l'utilisateur au groupe mais il n'a toujours pas accès</b></summary>

Les groupes sont lus à l'ouverture de session (jeton Kerberos) : il doit fermer et rouvrir sa session.
</details>

<details>
<summary><b>Get-TTWifiInfo n'affiche pas le nom du réseau</b></summary>

Depuis Windows 11 24H2, `netsh wlan` exige que les services de localisation soient autorisés (Paramètres › Confidentialité › Localisation).
</details>

<details>
<summary><b>gpupdate à distance n'applique pas les stratégies utilisateur</b></summary>

`gpupdate /target:user` lancé via WinRM vise la session du technicien. `Invoke-TTGpUpdate` utilise `Invoke-GPUpdate` (console GPMC) qui crée une tâche dans la session de chaque utilisateur connecté.
</details>

<details>
<summary><b>« PowerShell 2.0 sur PC-XX : version 3.0 minimum requise »</b></summary>

Le poste est un Windows 7 / Server 2008 R2 sans mise à jour de PowerShell. Installez WMF 5.1 (nécessite .NET Framework 4.5.2), puis relancez. `Test-TTCompatibility` liste tous les postes concernés.
</details>

<details>
<summary><b>Pourquoi rester en Windows PowerShell 5.1 ?</b></summary>

Le module ActiveDirectory, `Test-ComputerSecureChannel` et plusieurs outils Windows y fonctionnent nativement. En PowerShell 7, le module AD passe par une session de compatibilité (objets désérialisés) et `Test-ComputerSecureChannel` n'existe pas.
</details>

---

## 16. Structure du projet et contribution

```
toolbox_windows/
├─ TechToolbox/                    Le module
│  ├─ TechToolbox.psd1 / .psm1     Manifeste et chargement
│  ├─ Config/                      Configuration par défaut
│  ├─ Public/
│  │  ├─ Core/                     Menu, aide, configuration, journal
│  │  ├─ Poste/                    Inventaire, diagnostic, réparation, réseau, profils, GPO, à distance
│  │  └─ AD/                       Comptes, cycle de vie, groupes, audit, LAPS/BitLocker, droits
│  ├─ Private/                     Compatibilité, journal, exécution distante, rapports, texte, droits, catalogue
│  ├─ Templates/                   CSV d'import, exemple de configuration client
│  ├─ Tests/                       Tests Pester
│  ├─ fr-FR/, en-US/               about_TechToolbox (Get-Help about_TechToolbox)
├─ Build/New-TTDocs.ps1            Génère docs/Commandes.md depuis l'aide intégrée
├─ docs/Commandes.md               Référence des commandes
├─ Install-TechToolbox.ps1         Installation / mise à jour
├─ Lancer-TechToolbox.cmd          Lancement sans installation
└─ CHANGELOG.md
```

### Ajouter une commande

1. Créez la fonction dans `Public/<Thème>/` avec une aide complète (`.SYNOPSIS`, `.DESCRIPTION`, au moins un `.EXAMPLE`).
2. Pour agir sur des postes : écrivez un bloc qui renvoie des objets avec `ComputerName = $env:COMPUTERNAME`, et passez-le à `Invoke-TTCommand` (local et distant gérés). Dans ce bloc, utilisez les fonctions de compatibilité `Get-TTcNet`, `Get-TTcVolume`, `Get-TTcPrinter`, `Get-TTcBitLocker`, `Get-TTcAntivirus`, `Resolve-TTcName`, `Get-TTcOSInfo`, `Test-TTcCommand` plutôt que les commandes récentes : elles sont injectées automatiquement sur la cible et fonctionnent de Windows 7 à Windows 11.
3. Si elle modifie quelque chose : `[CmdletBinding(SupportsShouldProcess)]` et `Write-TTLog -Level Action`.
4. Ajoutez-la à `FunctionsToExport` (manifeste) et au catalogue (`Private/Catalog.ps1`), éventuellement au menu.
5. Enregistrez le fichier en **UTF-8 avec BOM**.
6. Lancez les tests et régénérez la documentation :

```powershell
Invoke-Pester .\TechToolbox\Tests -Output Detailed     # Pester 5
.\Build\New-TTDocs.ps1
```

Les tests vérifient notamment que chaque commande a un synopsis et un exemple, figure dans le catalogue, accepte `-WhatIf` si elle modifie quelque chose, et que les fichiers sont en UTF-8 avec BOM.
