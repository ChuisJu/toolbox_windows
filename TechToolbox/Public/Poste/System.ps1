function Get-TTStartupItem {
    <#
    .SYNOPSIS
        Tout ce qui se lance au démarrage ou à l'ouverture de session (clés Run, dossiers Démarrage, tâches planifiées).
    .EXAMPLE
        Get-TTStartupItem -ComputerName PC07 | Format-Table Source, Nom, Utilisateur, Commande -Wrap
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            $item = { param($src, $name, $cmd, $user) [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Source = $src; Nom = $name; Commande = $cmd; Utilisateur = $user } }
            $keys = @{
                'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'             = 'Tous (Run)'
                'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'         = 'Tous (RunOnce)'
                'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run' = 'Tous (Run 32 bits)'
            }
            foreach ($k in $keys.Keys) {
                $p = Get-ItemProperty $k -ErrorAction SilentlyContinue
                if ($p) { $p.PSObject.Properties | Where-Object Name -notlike 'PS*' | ForEach-Object { & $item 'Registre' $_.Name $_.Value $keys[$k] } }
            }
            foreach ($h in Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^S-1-5-21-[\d-]+$' }) {
                $user = try { ([Security.Principal.SecurityIdentifier]$h.PSChildName).Translate([Security.Principal.NTAccount]).Value } catch { $h.PSChildName }
                foreach ($sub in 'Run', 'RunOnce') {
                    $p = Get-ItemProperty "Registry::$($h.Name)\Software\Microsoft\Windows\CurrentVersion\$sub" -ErrorAction SilentlyContinue
                    if ($p) { $p.PSObject.Properties | Where-Object Name -notlike 'PS*' | ForEach-Object { & $item "Registre ($sub)" $_.Name $_.Value $user } }
                }
            }
            $folders = @("$env:ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp") +
                @(Get-ChildItem 'C:\Users' -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup' })
            foreach ($f in $folders) {
                Get-ChildItem -LiteralPath $f -File -ErrorAction SilentlyContinue | Where-Object Name -ne 'desktop.ini' |
                    ForEach-Object { & $item 'Dossier Démarrage' $_.Name $_.FullName $(if ($f -like 'C:\Users\*') { ($f -split '\\')[2] } else { 'Tous' }) }
            }
            if (-not (Test-TTcCommand Get-ScheduledTask)) {
                & $item 'Tâche planifiée' '(non analysées : Windows 7 / 2008 R2)' 'schtasks /query /v' ''
                return
            }
            Get-ScheduledTask -ErrorAction SilentlyContinue | Where-Object { $_.State -ne 'Disabled' -and $_.TaskPath -notlike '\Microsoft\*' } | ForEach-Object {
                $t = $_
                $kinds = @($t.Triggers | ForEach-Object { $_.CimClass.CimClassName })
                if ($kinds -match 'Logon|Boot') {
                    & $item "Tâche planifiée ($(($kinds -match 'Logon|Boot') -replace 'MSFT_Task|Trigger' -join ', '))" ($t.TaskPath + $t.TaskName) (($t.Actions | ForEach-Object { "$($_.Execute) $($_.Arguments)".Trim() }) -join ' ; ') $t.Principal.UserId
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}

function Get-TTPerformance {
    <#
    .SYNOPSIS
        Instantané de charge : processeur, mémoire, disque, et les processus les plus gourmands.
    .DESCRIPTION
        Utilise les compteurs CIM (noms indépendants de la langue, contrairement à Get-Counter
        dont les chemins sont traduits sur un Windows français).
    .EXAMPLE
        Get-TTPerformance -ComputerName PC07
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [int]$Top = 5,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            param($Top)
            $null = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process     # premier échantillon (valeurs nulles)
            Start-Sleep -Seconds 2
            $cpu  = (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
            $os   = Get-CimInstance Win32_OperatingSystem
            $disk = Get-CimInstance Win32_PerfFormattedData_PerfDisk_PhysicalDisk -Filter "Name='_Total'"
            $cores = (Get-CimInstance Win32_ComputerSystem).NumberOfLogicalProcessors
            $procs = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process | Where-Object { $_.Name -notin '_Total', 'Idle' }
            $topCpu = $procs | Sort-Object PercentProcessorTime -Descending | Select-Object -First $Top |
                ForEach-Object { '{0} {1}%' -f ($_.Name -replace '#\d+$'), [math]::Round($_.PercentProcessorTime / $cores) }
            $topRam = $procs | Sort-Object WorkingSetPrivate -Descending | Select-Object -First $Top |
                ForEach-Object { '{0} {1} Mo' -f ($_.Name -replace '#\d+$'), [math]::Round($_.WorkingSetPrivate / 1MB) }
            $ramPct = [math]::Round((1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize) * 100)
            $alerts = @()
            if ($cpu -gt 85) { $alerts += "Processeur à $cpu %" }
            if ($ramPct -gt 90) { $alerts += "Mémoire à $ramPct %" }
            if ($disk.PercentDiskTime -gt 90) { $alerts += 'Disque saturé' }
            [PSCustomObject]@{
                ComputerName = $env:COMPUTERNAME
                CPUPct       = $cpu
                RAMPct       = $ramPct
                RAMLibreGo   = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
                DisqueActifPct = [math]::Min(100, $disk.PercentDiskTime)
                FileDisque   = $disk.CurrentDiskQueueLength
                TopCPU       = $topCpu -join ', '
                TopRAM       = $topRam -join ', '
                Alertes      = $alerts -join ' | '
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $Top -Credential $Credential
    }
}

function Get-TTUpdateStatus {
    <#
    .SYNOPSIS
        État Windows Update : dernière installation réussie, mises à jour en attente, échecs récents, serveur WSUS.
    .DESCRIPTION
        La recherche des mises à jour en attente interroge Windows Update ou WSUS : compter 30 s à 2 min par poste.
    .EXAMPLE
        Get-TTUpdateStatus -ComputerName PC07
    .EXAMPLE
        Get-TTUpdateStatus -ComputerName PC07 -SkipSearch
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [switch]$SkipSearch,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            param($Skip)
            $session = New-Object -ComObject Microsoft.Update.Session
            $searcher = $session.CreateUpdateSearcher()
            $last = try { (New-Object -ComObject Microsoft.Update.AutoUpdate).Results.LastInstallationSuccessDate } catch { $null }
            $pending = $null; $titles = ''; $err = ''
            if (-not $Skip) {
                try {
                    $r = $searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
                    $pending = $r.Updates.Count
                    $titles = (@($r.Updates) | Select-Object -First 5 | ForEach-Object { $_.Title }) -join ' ; '
                } catch { $err = $_.Exception.Message }
            }
            $count = $searcher.GetTotalHistoryCount()
            $failed = @()
            if ($count -gt 0) {
                $failed = @($searcher.QueryHistory(0, [math]::Min($count, 50)) | Where-Object { $_.ResultCode -eq 4 -and $_.Date -gt (Get-Date).AddDays(-30) } |
                    ForEach-Object { '{0} (0x{1:X8})' -f $_.Title, $_.HResult })
            }
            $pol = Get-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -ErrorAction SilentlyContinue
            [PSCustomObject]@{
                ComputerName      = $env:COMPUTERNAME
                DerniereInstall   = $last
                JoursDepuis       = if ($last) { [int]((Get-Date) - $last).TotalDays } else { $null }
                EnAttente         = $pending
                Exemples          = $titles
                EchecsSur30j      = $failed.Count
                DernierEchec      = $failed | Select-Object -First 1
                ServeurWSUS       = $pol.WUServer
                RebootAttente     = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
                Erreur            = $err
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $SkipSearch.IsPresent -Credential $Credential
    }
}

function Get-TTBatteryHealth {
    <#
    .SYNOPSIS
        Usure de la batterie (capacité actuelle / capacité d'origine) et nombre de cycles.
    .EXAMPLE
        Get-TTBatteryHealth -ComputerName PORTABLE12
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            $static = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue)
            if ($static.Count -eq 0) { return [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Batterie = 'Aucune'; CapaciteOrigine = $null; CapaciteActuelle = $null; UsurePct = $null; Cycles = $null; ChargePct = $null; Resultat = 'OK' } }
            $full   = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue)
            $cycles = @(Get-CimInstance -Namespace root\wmi -ClassName BatteryCycleCount -ErrorAction SilentlyContinue)
            $charge = (Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1).EstimatedChargeRemaining
            for ($i = 0; $i -lt $static.Count; $i++) {
                $design = $static[$i].DesignedCapacity
                $now = if ($full.Count -gt $i) { $full[$i].FullChargedCapacity } else { $null }
                $wear = if ($design -and $now) { [math]::Round((1 - $now / $design) * 100) } else { $null }
                [PSCustomObject]@{
                    ComputerName     = $env:COMPUTERNAME
                    Batterie         = $static[$i].DeviceName
                    CapaciteOrigine  = $design
                    CapaciteActuelle = $now
                    UsurePct         = $wear
                    Cycles           = if ($cycles.Count -gt $i) { $cycles[$i].CycleCount } else { $null }
                    ChargePct        = $charge
                    Resultat         = if ($null -eq $wear) { 'AVERT' } elseif ($wear -ge 40) { 'KO' } elseif ($wear -ge 25) { 'AVERT' } else { 'OK' }
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}

function Get-TTWifiInfo {
    <#
    .SYNOPSIS
        Connexion Wi-Fi : réseau, point d'accès, signal, canal, débits, bande.
    .DESCRIPTION
        Lit netsh wlan show interfaces (sortie traduite : analyse indépendante de la langue).
        Windows 11 24H2 et suivants : les services de localisation doivent être autorisés,
        sinon le SSID n'est pas communiqué.
    .EXAMPLE
        Get-TTWifiInfo -ComputerName PORTABLE12
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            $raw = @(netsh.exe wlan show interfaces 2>$null)
            $h = [ordered]@{}
            foreach ($l in $raw) { if ($l -match '^\s{2,}([^:]+?)\s*:\s(.*)$') { if (-not $h.Contains($Matches[1].Trim())) { $h[$Matches[1].Trim()] = $Matches[2].Trim() } } }
            $get = { param($pattern) foreach ($k in $h.Keys) { if ($k -match $pattern) { return $h[$k] } } }
            if ($h.Count -eq 0) { return [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Etat = 'Pas de carte Wi-Fi ou service WLAN arrêté'; SSID = $null; Signal = $null; Resultat = 'AVERT' } }
            $signal = [int]((& $get '^Signal') -replace '\D', '')
            [PSCustomObject]@{
                ComputerName = $env:COMPUTERNAME
                Etat         = & $get '^(State|État|Etat)$'
                SSID         = & $get '^SSID$'
                PointAcces   = & $get 'BSSID|AP BSSID'
                Signal       = $signal
                Canal        = & $get '^(Channel|Canal)$'
                Bande        = & $get '^(Band|Bande)$'
                Norme        = & $get '^(Radio type|Type de radio)$'
                ReceptionMb  = & $get '(Receive|réception)'
                EmissionMb   = & $get '(Transmit|transmission)'
                Securite     = & $get '^(Authentication|Authentification)$'
                Resultat     = if ($signal -lt 40) { 'KO' } elseif ($signal -lt 60) { 'AVERT' } else { 'OK' }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}

function Get-TTMappedDrive {
    <#
    .SYNOPSIS
        Lecteurs réseau mappés de chaque utilisateur connecté (lettre, chemin, compte).
    .DESCRIPTION
        Lit les ruches chargées (HKEY_USERS\<SID>\Network) : seuls les lecteurs persistants
        des utilisateurs ayant une session ouverte apparaissent.
    .EXAMPLE
        Get-TTMappedDrive -ComputerName PC07
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            foreach ($h in Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^S-1-5-21-[\d-]+$' }) {
                $user = try { ([Security.Principal.SecurityIdentifier]$h.PSChildName).Translate([Security.Principal.NTAccount]).Value } catch { $h.PSChildName }
                Get-ChildItem "Registry::$($h.Name)\Network" -ErrorAction SilentlyContinue | ForEach-Object {
                    $p = Get-ItemProperty $_.PSPath
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Utilisateur = $user; Lecteur = "$($_.PSChildName.ToUpper()):"; Chemin = $p.RemotePath; CompteConnexion = $p.UserName }
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}

function Get-TTPrinterStatus {
    <#
    .SYNOPSIS
        Imprimantes installées sur le poste : état, pilote, port, adresse, travaux en attente, joignabilité.
    .DESCRIPTION
        Les connexions d'imprimantes partagées propres à un utilisateur (\\serveur\imprimante)
        ne sont visibles que dans sa session.
    .EXAMPLE
        Get-TTPrinterStatus -ComputerName PC07 | Where-Object Resultat -ne 'OK'
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            Get-TTcPrinter | ForEach-Object {
                $addr = $_.Address
                $reach = if ($addr) { Test-Connection -ComputerName $addr -Count 1 -Quiet -ErrorAction SilentlyContinue } else { $null }
                $status = $_.Status
                [PSCustomObject]@{
                    ComputerName = $env:COMPUTERNAME
                    Imprimante   = $_.Name
                    Defaut       = $_.Default
                    Etat         = $status
                    Travaux      = $_.Jobs
                    Pilote       = $_.Driver
                    Port         = $_.Port
                    Adresse      = $addr
                    Joignable    = $reach
                    Resultat     = if ($reach -eq $false -or $status -match 'Error|Offline|PaperJam|NoToner|Stopped|Erreur') { 'KO' } elseif ($_.Jobs -gt 0 -or $status -notmatch 'Normal|Idle|Printing|^0$|^$') { 'AVERT' } else { 'OK' }
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
    }
}

function Get-TTCertificate {
    <#
    .SYNOPSIS
        Certificats de l'ordinateur expirés ou expirant bientôt (magasin Personnel, et Utilisateur en local).
    .EXAMPLE
        Get-TTCertificate -Days 30 -ComputerName SRV-WEB01
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [int]$Days = 30,
        [switch]$All,
        [pscredential]$Credential
    )
    begin { $all2 = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all2.Add($c) } }
    end {
        $sb = {
            param($Days, $ShowAll)
            $limit = (Get-Date).AddDays($Days)
            foreach ($store in 'Cert:\LocalMachine\My', 'Cert:\CurrentUser\My') {
                Get-ChildItem $store -ErrorAction SilentlyContinue | Where-Object { $ShowAll -or $_.NotAfter -lt $limit } | ForEach-Object {
                    [PSCustomObject]@{
                        ComputerName = $env:COMPUTERNAME
                        Magasin      = $store -replace 'Cert:\\'
                        Sujet        = $_.Subject
                        Emetteur     = $_.Issuer
                        ExpireLe     = $_.NotAfter
                        JoursRestants = [int]($_.NotAfter - (Get-Date)).TotalDays
                        ClePrivee    = $_.HasPrivateKey
                        Empreinte    = $_.Thumbprint
                        Resultat     = if ($_.NotAfter -lt (Get-Date)) { 'KO' } elseif ($_.NotAfter -lt $limit) { 'AVERT' } else { 'OK' }
                    }
                }
            }
        }
        Invoke-TTCommand -ComputerName $all2 -ScriptBlock $sb -ArgumentList $Days, $All.IsPresent -Credential $Credential | Sort-Object ExpireLe
    }
}

function Sync-TTTime {
    <#
    .SYNOPSIS
        Resynchronise l'horloge (w32tm /resync) et affiche la source de temps et le décalage.
    .DESCRIPTION
        Un décalage de plus de 5 minutes avec le contrôleur de domaine bloque Kerberos (ouverture de session, accès aux partages).
    .EXAMPLE
        Sync-TTTime -ComputerName PC07
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        if (-not $PSCmdlet.ShouldProcess(($all -join ', '), 'Resynchroniser l''horloge')) { return }
        $sb = {
            $null = Start-Service w32time -ErrorAction SilentlyContinue
            $out = w32tm.exe /resync /force 2>&1
            $ok = $LASTEXITCODE -eq 0
            $src = (w32tm.exe /query /source 2>$null | Select-Object -First 1)
            [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Source = "$src".Trim(); Heure = Get-Date; Resultat = $(if ($ok) { 'OK' } else { 'KO' }); Detail = (($out | Where-Object { $_ -match '\S' }) -join ' ') }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -Credential $Credential
        Write-TTLog -Level Action -Target ($all -join ',') -Message 'Resynchronisation de l''heure'
    }
}

function Search-TTEvent {
    <#
    .SYNOPSIS
        Recherche un mot dans les journaux d'événements (Système, Application, ou autres) sur une période.
    .EXAMPLE
        Search-TTEvent -Keyword 'disque' -Hours 48 -ComputerName PC07
    .EXAMPLE
        Search-TTEvent -LogName 'Microsoft-Windows-PrintService/Admin' -Level Error -Hours 24
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [string[]]$LogName = @('System', 'Application'),
        [string]$Keyword,
        [int[]]$Id,
        [ValidateSet('Critical', 'Error', 'Warning', 'Information')][string[]]$Level,
        [int]$Hours = 24,
        [int]$MaxEvents = 200,
        [pscredential]$Credential
    )
    $map = @{ Critical = 1; Error = 2; Warning = 3; Information = 4 }
    $lv = @($Level | ForEach-Object { $map[$_] })
    $sb = {
        param($Logs, $Kw, $Ids, $Levels, $H, $Max)
        foreach ($log in $Logs) {
            $f = @{ LogName = $log; StartTime = (Get-Date).AddHours(-$H) }
            if ($Ids)    { $f.Id = $Ids }
            if ($Levels) { $f.Level = $Levels }
            Get-WinEvent -FilterHashtable $f -MaxEvents $Max -ErrorAction SilentlyContinue |
                Where-Object { -not $Kw -or $_.Message -like "*$Kw*" -or $_.ProviderName -like "*$Kw*" } |
                ForEach-Object {
                    [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Date = $_.TimeCreated; Journal = $log; Niveau = $_.LevelDisplayName; Id = $_.Id; Source = $_.ProviderName; Message = (($_.Message -split "`r?`n")[0]) }
                }
        }
    }
    Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList $LogName, $Keyword, $Id, $lv, $Hours, $MaxEvents -Credential $Credential |
        Sort-Object Date -Descending
}

function Restart-TTService {
    <#
    .SYNOPSIS
        Redémarre un service (et ses dépendants) sur un ou plusieurs postes, puis affiche son état.
    .EXAMPLE
        Restart-TTService -Name Spooler, wuauserv -ComputerName PC07
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)][string[]]$Name,
        [Parameter(ValueFromPipelineByPropertyName)][Alias('CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [pscredential]$Credential
    )
    if (-not $PSCmdlet.ShouldProcess(($ComputerName -join ', '), "Redémarrer : $($Name -join ', ')")) { return }
    $sb = {
        param($Names)
        foreach ($n in $Names) {
            try {
                $s = Get-Service -Name $n -ErrorAction Stop
                if ($s.StartType -eq 'Disabled') { throw "service désactivé" }
                Restart-Service -InputObject $s -Force -ErrorAction Stop
                $s.Refresh()
                [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Service = $s.Name; Libelle = $s.DisplayName; Etat = "$($s.Status)"; Resultat = 'OK' }
            } catch {
                [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Service = $n; Libelle = ''; Etat = ''; Resultat = "KO : $($_.Exception.Message)" }
            }
        }
    }
    Invoke-TTCommand -ComputerName $ComputerName -ScriptBlock $sb -ArgumentList (, $Name) -Credential $Credential
    Write-TTLog -Level Action -Target ($ComputerName -join ',') -Message "Services redémarrés : $($Name -join ', ')"
}

function Uninstall-TTSoftware {
    <#
    .SYNOPSIS
        Désinstalle silencieusement un logiciel (MSI ou programme fournissant une désinstallation silencieuse).
    .DESCRIPTION
        -WhatIf liste ce qui serait désinstallé. Plusieurs correspondances : préciser le nom ou ajouter -All.
        Les programmes sans désinstallation silencieuse connue sont signalés, pas lancés
        (une fenêtre bloquerait la session distante).
    .EXAMPLE
        Uninstall-TTSoftware -Name '*Adobe Acrobat Reader*' -ComputerName PC07 -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
    param(
        [Parameter(Mandatory)][string]$Name,
        [string[]]$ComputerName = $env:COMPUTERNAME,
        [switch]$All,
        [pscredential]$Credential
    )
    $found = @(Get-TTInstalledSoftware -ComputerName $ComputerName -Name $Name -Credential $Credential | Where-Object Portee -ne 'Utilisateur')
    if ($found.Count -eq 0) { Write-Warning "Aucun logiciel « $Name » (installé pour la machine)."; return }
    $byPc = $found | Group-Object ComputerName
    foreach ($g in $byPc) {
        if ($g.Count -gt 1 -and -not $All) {
            Write-Warning "$($g.Name) : $($g.Count) logiciels correspondent ($(($g.Group.Nom) -join ' ; ')). Précisez -Name ou ajoutez -All."
            continue
        }
        foreach ($s in $g.Group) {
            if (-not $PSCmdlet.ShouldProcess("$($s.Nom) $($s.Version) sur $($g.Name)", 'Désinstaller')) { continue }
            $sb = {
                param($Cmd)
                $guid = [regex]::Match($Cmd, '\{[0-9A-Fa-f\-]{36}\}').Value
                if ($Cmd -match 'msiexec' -and $guid) {
                    $p = Start-Process msiexec.exe -ArgumentList "/x $guid /qn /norestart" -Wait -PassThru
                    $code = $p.ExitCode
                } elseif ($Cmd -match '/S\b|/silent|/quiet|/qn|--silent|-s\b') {
                    $p = Start-Process cmd.exe -ArgumentList "/c `"$Cmd`"" -Wait -PassThru -WindowStyle Hidden
                    $code = $p.ExitCode
                } else {
                    return [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Code = $null; Resultat = 'Non lancé : pas de désinstallation silencieuse connue'; Commande = $Cmd }
                }
                [PSCustomObject]@{ ComputerName = $env:COMPUTERNAME; Code = $code; Resultat = $(switch ($code) { 0 { 'OK' } 3010 { 'OK (redémarrage requis)' } 1605 { 'Déjà absent' } default { "KO (code $code)" } }); Commande = $Cmd }
            }
            $r = Invoke-TTCommand -ComputerName $g.Name -ScriptBlock $sb -ArgumentList $s.Desinstall -Credential $Credential
            $r | Add-Member -NotePropertyName Logiciel -NotePropertyValue "$($s.Nom) $($s.Version)" -PassThru
            Write-TTLog -Level Action -Target $g.Name -Message "Désinstallation de $($s.Nom) $($s.Version) : $($r.Resultat)"
        }
    }
}
