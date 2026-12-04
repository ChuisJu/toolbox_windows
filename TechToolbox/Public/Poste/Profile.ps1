function Get-TTUserProfile {
    <#
    .SYNOPSIS
        Profils utilisateurs d'un poste : chemin, chargé ou non, dernière utilisation, anomalies.
    .DESCRIPTION
        Détecte les profils temporaires (TEMP), les clés .bak (cause classique de
        « Nous ne pouvons pas nous connecter à votre compte ») et les dossiers orphelins.
    .EXAMPLE
        Get-TTUserProfile -ComputerName PC07
    .EXAMPLE
        Get-TTUserProfile -ComputerName PC07 -Size | Sort-Object TailleGo -Descending
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [switch]$Size,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            param($WithSize)
            $list = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
            $keys = Get-ChildItem $list | Where-Object { $_.PSChildName -like 'S-1-5-21-*' }
            $known = @()
            foreach ($k in $keys) {
                $sid = $k.PSChildName -replace '\.bak$', ''
                $path = (Get-ItemProperty $k.PSPath).ProfileImagePath
                $known += $path
                $user = try { ([Security.Principal.SecurityIdentifier]$sid).Translate([Security.Principal.NTAccount]).Value } catch { "(SID inconnu) $sid" }
                $ntuser = Join-Path $path 'NTUSER.DAT'
                $anom = @()
                if ($k.PSChildName -like '*.bak') { $anom += 'Clé .bak (profil temporaire probable)' }
                if ($path -match '\\TEMP(\.|$)') { $anom += 'Profil temporaire' }
                if (-not (Test-Path -LiteralPath $path)) { $anom += 'Dossier absent' }
                [PSCustomObject]@{
                    ComputerName = $env:COMPUTERNAME
                    Utilisateur  = $user
                    Chemin       = $path
                    Charge       = Test-Path "Registry::HKEY_USERS\$sid"
                    DerniereUtil = if (Test-Path -LiteralPath $ntuser) { (Get-Item -LiteralPath $ntuser -Force).LastWriteTime } else { $null }
                    TailleGo     = if ($WithSize -and (Test-Path -LiteralPath $path)) { [math]::Round(((Get-ChildItem -LiteralPath $path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum) / 1GB, 2) } else { $null }
                    SID          = $sid
                    Anomalies    = $anom -join ', '
                }
            }
            Get-ChildItem 'C:\Users' -Directory -ErrorAction SilentlyContinue |
                Where-Object { $known -notcontains $_.FullName -and @('Public', 'Default', 'Default User', 'All Users') -notcontains $_.Name } |
                ForEach-Object {
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Utilisateur = '-'; Chemin = $_.FullName; Charge = $false; DerniereUtil = $_.LastWriteTime; TailleGo = $null; SID = ''; Anomalies = 'Dossier orphelin (pas de clé ProfileList)' }
                }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $Size.IsPresent -Credential $Credential
    }
}

function Reset-TTUserProfile {
    <#
    .SYNOPSIS
        Réinitialise un profil corrompu : un profil neuf est créé à la prochaine connexion, l'ancien est conservé.
    .DESCRIPTION
        1. Refuse si le profil est chargé (utilisateur connecté)
        2. Exporte la clé ProfileList (C:\ProgramData\TechToolbox\Backup)
        3. Renomme le dossier en <nom>.old_<date> (données récupérables)
        4. Supprime la clé ProfileList (et sa variante .bak)
        Les données (Bureau, Documents, favoris...) sont à recopier depuis le dossier .old.
    .EXAMPLE
        Reset-TTUserProfile -ComputerName PC07 -UserName marie.dupont -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [string]$ComputerName = $env:COMPUTERNAME,
        [Parameter(Mandatory)][string]$UserName,
        [pscredential]$Credential
    )
    if (-not $PSCmdlet.ShouldProcess("$UserName sur $ComputerName", 'Réinitialiser le profil (dossier renommé, clé supprimée)')) { return }
    $sb = {
        param($User)
        $leaf = ($User -split '\\')[-1]
        $list = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
        $keys = @(Get-ChildItem $list | Where-Object { (Get-ItemProperty $_.PSPath).ProfileImagePath -match "\\$([regex]::Escape($leaf))(\.[^\\]+)?$" -and $_.PSChildName -like 'S-1-5-21-*' })
        if ($keys.Count -eq 0) { throw "Aucun profil trouvé pour $leaf" }
        $sid = $keys[0].PSChildName -replace '\.bak$', ''
        if (Test-Path "Registry::HKEY_USERS\$sid") { throw "Le profil de $leaf est chargé : l'utilisateur doit fermer sa session (ou redémarrer le poste)." }
        $stamp = Get-Date -Format 'yyyyMMdd_HHmm'
        $bdir = 'C:\ProgramData\TechToolbox\Backup'
        New-Item $bdir -ItemType Directory -Force | Out-Null
        $done = @()
        foreach ($k in $keys) {
            $path = (Get-ItemProperty $k.PSPath).ProfileImagePath
            $regFile = Join-Path $bdir ("ProfileList_{0}_{1}_{2}.reg" -f $leaf, $k.PSChildName, $stamp)
            & reg.exe export ("HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\" + $k.PSChildName) $regFile /y | Out-Null
            if ((Test-Path -LiteralPath $path) -and $path -notmatch '\.old_\d') {
                Rename-Item -LiteralPath $path -NewName ("{0}.old_{1}" -f (Split-Path $path -Leaf), $stamp) -ErrorAction Stop
                $done += "Dossier renommé : $path.old_$stamp"
            }
            Remove-Item -LiteralPath $k.PSPath -Recurse -Force
            $done += "Clé supprimée : $($k.PSChildName) (sauvegarde $regFile)"
        }
        [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Utilisateur = $leaf; Actions = $done -join ' | ' }
    }
    $r = Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList $UserName -Credential $Credential
    if ($r) { Write-TTLog -Level Action -Target "$ComputerName\$UserName" -Message "Profil réinitialisé : $($r.Actions)" }
    $r
}

function Clear-TTAppCache {
    <#
    .SYNOPSIS
        Vide le cache de Teams, Outlook, Edge ou Chrome pour un utilisateur, en local ou à distance.
    .DESCRIPTION
        Ferme l'application pour cet utilisateur uniquement, puis vide son cache.
        Teams : nouveau Teams et Teams classique. Outlook : RoamCache et carnets hors connexion ;
        -RebuildOst renomme aussi les .ost (resynchronisation complète au prochain lancement).
        Ne touche ni aux messages, ni aux fichiers, ni aux mots de passe enregistrés.
    .EXAMPLE
        Clear-TTAppCache -App Teams -UserName marie.dupont -ComputerName PC07
    .EXAMPLE
        Clear-TTAppCache -App Outlook -UserName marie.dupont -RebuildOst -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][ValidateSet('Teams', 'Outlook', 'Edge', 'Chrome')][string[]]$App,
        [Parameter(Mandatory)][string]$UserName,
        [string[]]$ComputerName = $env:COMPUTERNAME,
        [switch]$RebuildOst,
        [pscredential]$Credential
    )
    if (($ComputerName | Where-Object { Test-TTLocalComputer $_ }) -and -not (Test-TTAdmin)) { throw 'Console administrateur requise (fermeture des applications d''un autre utilisateur).' }
    $simulate = -not $PSCmdlet.ShouldProcess("$UserName sur $($ComputerName -join ', ')", "Vider le cache : $($App -join ', ')")
    $sb = {
        param($User, $Apps, $Ost, $Simulate)
        $leaf = ($User -split '\\')[-1]
        $prof = Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' |
            ForEach-Object { (Get-ItemProperty $_.PSPath).ProfileImagePath } |
            Where-Object { (Split-Path $_ -Leaf) -eq $leaf } | Select-Object -First 1
        if (-not $prof) { throw "Profil de $leaf introuvable sur $env:COMPUTERNAME" }
        $L = Join-Path $prof 'AppData\Local'; $R = Join-Path $prof 'AppData\Roaming'
        $def = @{
            Teams   = @{ P = 'ms-teams', 'msteams', 'Teams'; D = @("$L\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams") + @('Cache', 'Code Cache', 'GPUCache', 'blob_storage', 'databases', 'IndexedDB', 'Local Storage', 'tmp' | ForEach-Object { "$R\Microsoft\Teams\$_" }) }
            Outlook = @{ P = 'OUTLOOK'; D = @("$L\Microsoft\Outlook\RoamCache", "$L\Microsoft\Outlook\Offline Address Books") }
            Edge    = @{ P = 'msedge'; D = @('Cache', 'Code Cache', 'GPUCache' | ForEach-Object { "$L\Microsoft\Edge\User Data\Default\$_" }) }
            Chrome  = @{ P = 'chrome'; D = @('Cache', 'Code Cache', 'GPUCache' | ForEach-Object { "$L\Google\Chrome\User Data\Default\$_" }) }
        }
        foreach ($a in $Apps) {
            $procs = @(Get-Process -Name $def[$a].P -IncludeUserName -ErrorAction SilentlyContinue | Where-Object { $_.UserName -and ($_.UserName -split '\\')[-1] -eq $leaf })
            if (-not $Simulate) { $procs | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }
            $size = 0; $count = 0
            foreach ($d in $def[$a].D) {
                if (-not (Test-Path -LiteralPath $d)) { continue }
                $files = @(Get-ChildItem -LiteralPath $d -Recurse -File -Force -ErrorAction SilentlyContinue)
                $size += ($files | Measure-Object Length -Sum).Sum; $count += $files.Count
                if (-not $Simulate) { Get-ChildItem -LiteralPath $d -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue }
            }
            $extra = ''
            if ($a -eq 'Outlook' -and $Ost) {
                $osts = @(Get-ChildItem "$L\Microsoft\Outlook" -Filter *.ost -ErrorAction SilentlyContinue)
                if (-not $Simulate) { $osts | ForEach-Object { Rename-Item -LiteralPath $_.FullName -NewName ($_.Name + '.old_' + (Get-Date -Format 'yyyyMMdd')) -ErrorAction SilentlyContinue } }
                $extra = "$($osts.Count) fichier(s) OST renommé(s)"
            }
            [PSCustomObject]@{
                ComputerName = $env:COMPUTERNAME; Utilisateur = $leaf; Application = $a
                ProcessusFermes = if ($Simulate) { "simulation ($($procs.Count))" } else { $procs.Count }
                Fichiers = $count; Mo = [math]::Round($size / 1MB, 1); Detail = $extra
            }
        }
    }
    $r = Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList $UserName, $App, $RebuildOst.IsPresent, $simulate -Credential $Credential
    if (-not $simulate) { Write-TTLog -Level Action -Target "$($ComputerName -join ',')\$UserName" -Message "Cache vidé : $($App -join ', ')$(if ($RebuildOst) { ' + OST' })" }
    $r
}

function Reset-TTOneDrive {
    <#
    .SYNOPSIS
        Réinitialise OneDrive (onedrive.exe /reset) pour l'utilisateur connecté, puis le relance.
    .DESCRIPTION
        À lancer dans la session de l'utilisateur (console NON administrateur) :
        OneDrive est une application par utilisateur. Les fichiers ne sont pas supprimés,
        la synchronisation repart de zéro (peut être longue).
    .EXAMPLE
        Reset-TTOneDrive
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $exe = @("$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe", "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe", "${env:ProgramFiles(x86)}\Microsoft OneDrive\OneDrive.exe") |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $exe) { throw 'OneDrive.exe introuvable pour cet utilisateur.' }
    if (Test-TTAdmin) { Write-Warning 'Console administrateur : la réinitialisation concerne le compte qui exécute la console. Lancez-la dans la session de l''utilisateur.' }
    if (-not $PSCmdlet.ShouldProcess($env:USERNAME, 'Réinitialiser OneDrive')) { return }
    Start-Process -FilePath $exe -ArgumentList '/reset' -Wait
    Start-Sleep -Seconds 5
    if (-not (Get-Process OneDrive -ErrorAction SilentlyContinue)) { Start-Process -FilePath $exe }
    Write-TTLog -Level Action -Target $env:USERNAME -Message 'OneDrive réinitialisé'
    [PSCustomObject]@{ Utilisateur = $env:USERNAME; OneDrive = $exe; Resultat = 'Réinitialisé et relancé' }
}

function Repair-TTOffice {
    <#
    .SYNOPSIS
        Lance la réparation de Microsoft 365 Apps / Office Click-to-Run (rapide ou en ligne).
    .DESCRIPTION
        Quick : quelques minutes, sans Internet. Online : réinstallation complète (téléchargement).
        Les applications Office ouvertes sont fermées. La réparation continue en arrière-plan.
    .EXAMPLE
        Repair-TTOffice -ComputerName PC07
    .EXAMPLE
        Repair-TTOffice -ComputerName PC07 -Type Online -Confirm:$false
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [ValidateSet('Quick', 'Online')][string]$Type = 'Quick',
        [pscredential]$Credential
    )
    if (-not $PSCmdlet.ShouldProcess(($ComputerName -join ', '), "Réparation Office ($Type) - les applications Office seront fermées")) { return }
    $sb = {
        param($T)
        $c2r = "$env:CommonProgramFiles\Microsoft Shared\ClickToRun\OfficeClickToRun.exe"
        $cfg = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration' -ErrorAction SilentlyContinue
        if (-not (Test-Path $c2r) -or -not $cfg) {
            return [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Version = ''; Resultat = 'KO'; Detail = 'Office Click-to-Run absent (MSI ou non installé)' }
        }
        $repair = if ($T -eq 'Online') { 'FullRepair' } else { 'QuickRepair' }
        $culture = ($cfg.ClientCulture, 'fr-fr' | Where-Object { $_ } | Select-Object -First 1)
        $a = "scenario=Repair platform=$($cfg.Platform) culture=$culture forceappshutdown=True RepairType=$repair DisplayLevel=False"
        Start-Process -FilePath $c2r -ArgumentList $a
        [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Version = $cfg.VersionToReport; Resultat = 'Lancée'; Detail = "$repair ($($cfg.Platform), $culture)" }
    }
    $r = Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList $Type -Credential $Credential
    Write-TTLog -Level Action -Target ($ComputerName -join ',') -Message "Réparation Office $Type lancée"
    $r
}
