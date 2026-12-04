# TechToolbox

Boîte à outils PowerShell du technicien de proximité : inventaire et dépannage des postes Windows, en local ou à distance, support Active Directory, rapports HTML/CSV et journal de toutes les actions.
Tout ce qui dépend de l'organisation (OU, groupes, format des logins, seuils, applications métier…) est dans un **fichier de configuration** : le même module sert chez tous les clients.

- Windows PowerShell 5.1 (Windows 10/11, Server 2016+). PowerShell 7 fonctionne pour la partie poste.
- Partie AD : RSAT « Outils AD DS » sur le poste du technicien, ou exécution depuis un DC.
- Partie distante : WinRM actif sur les postes cibles (GPO ou `Enable-PSRemoting`), compte administrateur des postes.

---

## Installation

```powershell
# Depuis le dossier (local ou partage réseau)
.\Install-TechToolbox.ps1                                  # pour l'utilisateur courant
.\Install-TechToolbox.ps1 -Scope AllUsers -WithConfig -Shortcut   # poste partagé, console admin

Import-Module TechToolbox
tt                                                         # menu interactif
```

Sans installation : double-clic sur **`Lancer-TechToolbox.cmd`** (ouvre le menu en administrateur).

---

## Configuration

| Emplacement (premier trouvé) | Usage |
|---|---|
| `Set-TTConfig -Path …` | Changer de client pendant la session |
| Variable d'environnement `TECHTOOLBOX_CONFIG` | Fichier commun sur un partage |
| `%ProgramData%\TechToolbox\TechToolbox.config.psd1` | Configuration du poste |
| `TechToolbox\Config\TechToolbox.config.psd1` | Valeurs par défaut (ne pas modifier) |

Le fichier de l'organisation ne contient **que les clés à changer** : le reste garde sa valeur par défaut.
Exemple complet : `TechToolbox\Templates\Exemple-Client.config.psd1`.

```powershell
New-TTConfigFile -Open                  # crée %ProgramData%\TechToolbox\TechToolbox.config.psd1
Get-TTConfig -Source                    # fichier actif
Set-TTConfig -Path \\srv\it$\TechToolbox\ClientB.psd1
```

Principales clés : `AD.UserOU`, `AD.DisabledUserOU`, `AD.LoginFormat` (`{prenom}.{nom}`, `{p}{nom}`…), `AD.DefaultGroups`, `AD.DepartmentGroups`, `LocalAdmin.Allowed`, `Network.ExtraTargets` (applications métier à tester), `Thresholds.*`, `ReportPath`, `LogPath` (un partage réseau centralise les journaux de toute l'équipe).

---

## Commandes

Toutes les commandes « poste » acceptent `-ComputerName` (plusieurs postes, en parallèle), le pipeline (`Get-ADComputer … | Get-TTComputerReport`) et `-Credential`.
Toutes les commandes qui modifient quelque chose acceptent `-WhatIf` et `-Confirm`.

### Poste de travail

| Commande | Rôle |
|---|---|
| `Get-TTComputerReport [-Html]` | Fiche complète + alertes (disque, uptime, reboot en attente, BitLocker, Defender) |
| `Get-TTDiskSpace` | Espace libre, état OK / AVERT / KO |
| `Get-TTInstalledSoftware -Name '*Office*'` | Logiciels (64/32 bits + profils), sans `Win32_Product` |
| `Test-TTPendingReboot` | Redémarrage en attente et sa cause |
| `Get-TTRestartHistory -Days 30` | Arrêts/redémarrages expliqués (qui, pourquoi, propre ou non) |
| `Get-TTAppCrash -Days 7` | Plantages regroupés par application |
| `Get-TTLocalAdmin` | Administrateurs locaux + contrôle de la liste autorisée |
| `Get-TTLoggedOnUser` | Sessions ouvertes (console, RDP) |
| `Test-TTNetwork [-Html]` | Diagnostic réseau du poste : IP, passerelle, DNS, DC, ports, canal sécurisé, heure, proxy, Internet, applis métier |
| `Repair-TTNetwork -Level Light\|Full` | Cache DNS, DHCP ; Full : Winsock + TCP/IP |
| `Repair-TTPrintSpooler` | Purge de la file d'impression + redémarrage du spouleur |
| `Clear-TTTempFile [-IncludeUpdateCache] [-IncludeRecycleBin]` | Nettoyage (`-WhatIf` = espace récupérable) |
| `Reset-TTWindowsUpdate` | Réinitialisation des composants Windows Update |
| `Send-TTUserMessage -Message '…'` | Message à l'utilisateur |
| `Restart-TTComputer -DelayMinutes 10` / `Stop-TTRestart` | Redémarrage avec préavis / annulation |
| `Invoke-TTFleetReport -Path postes.txt \| -SearchBase 'OU=Postes'` | Inventaire de parc → HTML + CSV, postes injoignables |

### Active Directory

| Commande | Rôle |
|---|---|
| `Find-TTUser dup` | Recherche souple (nom, prénom, login, mail, téléphone) |
| `Get-TTUser login` | Fiche support + diagnostic (désactivé, verrouillé, mot de passe expiré…) |
| `Unlock-TTUser login` / `Unlock-TTUser -All -Select` | Déverrouillage |
| `Reset-TTUserPassword login [-ToClipboard]` | Mot de passe généré, changement imposé, déverrouillage |
| `Find-TTLockoutSource login` | Poste à l'origine des verrouillages (événement 4740 du PDC) |
| `New-TTUser -Prenom -Nom -Service [-Modele]` | Création selon les règles (login unique sans accent, OU, groupes du service) |
| `Import-TTUser -Path arrivees.csv` | Création en masse + rapport ; colonnes configurables |
| `Copy-TTUserGroup -Source -Target [-Mode Mirror]` | « Mêmes droits que » |
| `Disable-TTUser login -Reason '…'` | Départ : sauvegarde JSON, désactivation, groupes retirés, déplacement |
| `Restore-TTUser login` | Retour : annule le départ depuis la sauvegarde |
| `Get-TTPasswordExpiry -Days 14` | Mots de passe qui expirent |
| `Get-TTStaleAccount -Type User\|Computer [-Disable]` | Comptes inactifs |
| `Get-TTADReport` | Rapport HTML de santé de l'annuaire |

### Outils

| Commande | Rôle |
|---|---|
| `Start-TechToolbox` (alias `tt`) | Menu interactif |
| `Get-TTLog -Days 7 -Level Action` | Journal : qui a fait quoi, quand, sur quoi |
| `New-TTPassword -Length 16` | Mot de passe aléatoire (sans caractères ambigus) |
| `ConvertTo-TTLogin -Prenom -Nom` | Login normalisé selon la configuration |

`Get-Help <commande> -Examples` pour chaque commande.

---

## Exemples d'automatisation

```powershell
# Rapport AD chaque lundi 7 h, sur un partage
$a = New-ScheduledTaskAction -Execute powershell.exe -Argument '-NoProfile -ExecutionPolicy Bypass -Command "Import-Module TechToolbox; Get-TTADReport -NoOpen"'
Register-ScheduledTask 'TechToolbox - Rapport AD' -Action $a -Trigger (New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At 7am) -User 'DOMAINE\svc-rapports' -Password (Read-Host)

# Postes de l'agence en alerte
Get-ADComputer -Filter * -SearchBase 'OU=Lyon,OU=Postes,DC=corp,DC=local' |
    Get-TTComputerReport | Where-Object Alertes | Select-Object ComputerName, Utilisateur, Alertes

# Arrivées de lundi
Import-TTUser -Path \\srv\rh$\arrivees.csv -WhatIf
Import-TTUser -Path \\srv\rh$\arrivees.csv -IncludePassword
```

---

## Points d'attention

- **Encodage** : les fichiers du module sont en UTF-8 **avec BOM** (indispensable pour Windows PowerShell 5.1 et les accents). Conservez-le si vous les modifiez (VS Code : « Enregistrer avec l'encodage › UTF-8 with BOM »).
- **CSV Excel** : « CSV (séparateur : point-virgule) » est en ANSI → `Import-TTUser -Encoding Default` (ou `Import.Encoding = 'Default'`). « CSV UTF-8 » → valeur par défaut.
- **Mots de passe** : jamais écrits dans le journal. `Import-TTUser -IncludePassword` les place dans le rapport CSV : à transmettre de façon sécurisée puis supprimer.
- **Droits** : les actions sur les postes exigent une console administrateur et des droits d'administrateur sur les cibles ; les actions AD, une délégation sur les OU concernées ; `Find-TTLockoutSource`, la lecture du journal Sécurité du PDC.
- **LastLogonDate** est répliquée avec 9 à 14 jours de retard : fiable pour les inactifs (> 30 j), pas pour « hier ».
- **Double saut** : une commande exécutée à distance ne peut pas accéder elle-même à un partage réseau.
- **Tests** : `Invoke-Pester .\TechToolbox\Tests` (Pester 5).

## Structure

```
TechToolbox\
  TechToolbox.psd1 / .psm1      Manifeste et chargement
  Config\                       Configuration par défaut
  Public\Core|Poste|AD\         Fonctions exportées
  Private\                      Journal, configuration, exécution distante, rapports, texte
  Templates\                    CSV d'import, exemple de configuration client
  Tests\                        Tests Pester
Install-TechToolbox.ps1         Installation / mise à jour
Lancer-TechToolbox.cmd          Lancement sans installation
```
