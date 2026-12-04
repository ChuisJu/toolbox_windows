# =============================================================================
#  Couche de compatibilité entre versions de Windows et de PowerShell
#
#  Les fonctions TTc-* ci-dessous sont :
#   - chargées dans le module (exécution locale, poste du technicien) ;
#   - injectées en tête de chaque bloc exécuté par Invoke-TTCommand (postes cibles).
#  Chacune utilise la commande moderne si elle existe sur la cible, sinon un équivalent
#  WMI/CIM ou un outil natif disponible depuis Windows 7 / Server 2008 R2.
#  Minimum sur les cibles : PowerShell 3.0 (WMF 3.0+ ; WMF 5.1 recommandé).
# =============================================================================

$script:TTCompatFunctions = @'
function Test-TTcCommand { param([string]$Name) [bool](Get-Command $Name -ErrorAction SilentlyContinue) }

function Get-TTcOSInfo {
    # Version lisible : DisplayVersion (20H2+), sinon ReleaseId (1507-2004), sinon numéro de build
    $os = Get-CimInstance Win32_OperatingSystem
    $nt = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $ver = if ($nt.DisplayVersion) { $nt.DisplayVersion } elseif ($nt.ReleaseId) { $nt.ReleaseId } else { '' }
    $caption = $os.Caption -replace '^Microsoft\s+', ''
    if ([int]$os.BuildNumber -ge 22000 -and $caption -match 'Windows 10') { $caption = $caption -replace 'Windows 10', 'Windows 11' }   # libellé erroné de certaines images
    [PSCustomObject]@{
        Caption   = $caption
        Version   = $ver
        Build     = [int]$os.BuildNumber
        UBR       = $nt.UBR
        Server    = ($os.ProductType -ne 1)
        Edition   = $nt.EditionID
        PSVersion = $PSVersionTable.PSVersion.ToString()
        LastBoot  = $os.LastBootUpTime
    }
}

function Get-TTcNet {
    # Cartes réseau actives : IPv4, passerelle, DNS, MAC, vitesse (Windows 7 : via WMI)
    if (Test-TTcCommand Get-NetIPConfiguration) {
        Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.NetAdapter.Status -eq 'Up' } | ForEach-Object {
            [PSCustomObject]@{
                Alias     = $_.InterfaceAlias
                IPv4      = @($_.IPv4Address.IPAddress)
                Gateway   = @($_.IPv4DefaultGateway.NextHop)
                DNS       = @($_.DNSServer | Where-Object AddressFamily -eq 2 | ForEach-Object { $_.ServerAddresses })
                MAC       = $_.NetAdapter.MacAddress
                LinkSpeed = $_.NetAdapter.LinkSpeed
            }
        }
    } else {
        Get-CimInstance Win32_NetworkAdapterConfiguration -Filter 'IPEnabled=TRUE' | ForEach-Object {
            $idx = $_.Index
            $ad = Get-CimInstance Win32_NetworkAdapter -Filter "Index=$idx"
            [PSCustomObject]@{
                Alias     = $ad.NetConnectionID
                IPv4      = @($_.IPAddress | Where-Object { $_ -match '^\d+\.' })
                Gateway   = @($_.DefaultIPGateway | Where-Object { $_ -match '^\d+\.' })
                DNS       = @($_.DNSServerSearchOrder)
                MAC       = $_.MACAddress
                LinkSpeed = if ($ad.Speed) { '{0} Mbps' -f [math]::Round($ad.Speed / 1e6) } else { '' }
            }
        }
    }
}

function Get-TTcVolume {
    # Disques locaux (Get-Volume depuis Windows 8 / 2012, sinon Win32_LogicalDisk)
    if (Test-TTcCommand Get-Volume) {
        Get-Volume | Where-Object { "$($_.DriveType)" -eq 'Fixed' -and $_.DriveLetter -and $_.Size -gt 0 } | ForEach-Object {
            [PSCustomObject]@{ Letter = "$($_.DriveLetter):"; Label = $_.FileSystemLabel; Size = [double]$_.Size; Free = [double]$_.SizeRemaining; Health = "$($_.HealthStatus)" }
        }
    } else {
        Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Where-Object { $_.Size -gt 0 } | ForEach-Object {
            [PSCustomObject]@{ Letter = $_.DeviceID; Label = $_.VolumeName; Size = [double]$_.Size; Free = [double]$_.FreeSpace; Health = '' }
        }
    }
}

function Get-TTcPrinter {
    # Imprimantes (Get-Printer depuis Windows 8 / 2012, sinon Win32_Printer)
    if (Test-TTcCommand Get-Printer) {
        $ports = @{}
        Get-PrinterPort -ErrorAction SilentlyContinue | ForEach-Object { $ports[$_.Name] = $_.PrinterHostAddress }
        Get-Printer -ErrorAction SilentlyContinue | ForEach-Object {
            [PSCustomObject]@{ Name = $_.Name; Default = $_.Default; Status = "$($_.PrinterStatus)"; Jobs = [int]$_.JobCount; Driver = $_.DriverName; Port = $_.PortName; Address = $ports[$_.PortName]; Shared = $_.Shared }
        }
    } else {
        $ports = @{}
        Get-CimInstance Win32_TCPIPPrinterPort -ErrorAction SilentlyContinue | ForEach-Object { $ports[$_.Name] = $_.HostAddress }
        $jobs = @(Get-CimInstance Win32_PrintJob -ErrorAction SilentlyContinue)
        $states = @{ 1 = 'Other'; 2 = 'Unknown'; 3 = 'Normal'; 4 = 'Printing'; 5 = 'Warmup'; 6 = 'Stopped'; 7 = 'Offline' }
        Get-CimInstance Win32_Printer -ErrorAction SilentlyContinue | ForEach-Object {
            $n = $_.Name
            [PSCustomObject]@{ Name = $n; Default = $_.Default; Status = $(if ($_.WorkOffline) { 'Offline' } else { $states[[int]$_.PrinterStatus] }); Jobs = @($jobs | Where-Object { $_.Name -like "$n,*" }).Count; Driver = $_.DriverName; Port = $_.PortName; Address = $ports[$_.PortName]; Shared = $_.Shared }
        }
    }
}

function Get-TTcBitLocker {
    # État BitLocker du lecteur système : On / Off / Inconnu (Win32_EncryptableVolume en repli)
    param([string]$Drive = $env:SystemDrive)
    if (Test-TTcCommand Get-BitLockerVolume) {
        try { return "$((Get-BitLockerVolume -MountPoint $Drive -ErrorAction Stop).ProtectionStatus)" } catch { }
    }
    try {
        $v = Get-CimInstance -Namespace 'root\CIMV2\Security\MicrosoftVolumeEncryption' -ClassName Win32_EncryptableVolume -Filter "DriveLetter='$Drive'" -ErrorAction Stop
        switch ([int]$v.ProtectionStatus) { 0 { 'Off' } 1 { 'On' } default { 'Inconnu' } }
    } catch { 'Inconnu' }
}

function Get-TTcAntivirus {
    # Antivirus : Defender (Windows 10 / 2016+), sinon Centre de sécurité (postes clients)
    if (Test-TTcCommand Get-MpComputerStatus) {
        try {
            $s = Get-MpComputerStatus -ErrorAction Stop
            return [PSCustomObject]@{ Produit = 'Microsoft Defender'; TempsReel = [bool]$s.RealTimeProtectionEnabled; SignaturesJours = [int]$s.AntivirusSignatureAge }
        } catch { }
    }
    try {
        $p = Get-CimInstance -Namespace root\SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop | Select-Object -First 1
        if ($p) {
            $hex = '{0:X6}' -f [int]$p.productState
            return [PSCustomObject]@{ Produit = $p.displayName; TempsReel = ($hex.Substring(2, 2) -in '10', '11'); SignaturesJours = $(if ($hex.Substring(4, 2) -eq '00') { 0 } else { 99 }) }
        }
    } catch { }
    $null
}

function Resolve-TTcName {
    # Résolution DNS (Resolve-DnsName depuis Windows 8, sinon .NET)
    param([string]$Name)
    if (Test-TTcCommand Resolve-DnsName) {
        (Resolve-DnsName -Name $Name -ErrorAction Stop -QuickTimeout | Where-Object IPAddress | Select-Object -First 1).IPAddress
    } else {
        ([Net.Dns]::GetHostAddresses($Name) | Where-Object AddressFamily -eq 'InterNetwork' | Select-Object -First 1).IPAddressToString
    }
}

function Get-TTcDomainController {
    # Contrôleurs de domaine annoncés dans le DNS (SRV), sinon nltest
    param([string]$Domain)
    if (Test-TTcCommand Resolve-DnsName) {
        @(Resolve-DnsName -Type SRV "_ldap._tcp.dc._msdcs.$Domain" -ErrorAction Stop | Where-Object NameTarget | Sort-Object Priority | Select-Object -ExpandProperty NameTarget -Unique)
    } else {
        $o = nltest.exe /dsgetdc:$Domain 2>$null
        @($o | Where-Object { $_ -match '^\s*DC:\s*\\\\(\S+)' } | ForEach-Object { $Matches[1] })
    }
}

function Get-TTcUserProcess {
    # Processus d'un utilisateur (sans -IncludeUserName, absent avant PowerShell 4)
    param([string[]]$Name, [string]$User)
    $leaf = ($User -split '\\')[-1]
    $filter = ($Name | ForEach-Object { "Name='$_.exe'" }) -join ' OR '
    Get-CimInstance Win32_Process -Filter $filter -ErrorAction SilentlyContinue | Where-Object {
        $o = Invoke-CimMethod -InputObject $_ -MethodName GetOwner -ErrorAction SilentlyContinue
        $o -and $o.User -eq $leaf
    } | ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue }
}
'@

# Chargement dans le module (poste du technicien)
. ([scriptblock]::Create($script:TTCompatFunctions))

$script:TTCompatGuard = @'
if ($PSVersionTable.PSVersion.Major -lt 3) { throw "PowerShell $($PSVersionTable.PSVersion) sur $env:COMPUTERNAME : version 3.0 minimum requise (installez WMF 5.1)." }
'@

function Add-TTCompat {
    # Injecte la couche de compatibilité dans un bloc (après son éventuel param())
    param([Parameter(Mandatory)][scriptblock]$ScriptBlock)
    $text = $ScriptBlock.ToString()
    $param = $ScriptBlock.Ast.ParamBlock
    $prefix = ''
    if ($param) {
        $p = $param.Extent.Text
        $i = $text.IndexOf($p)
        if ($i -ge 0) { $prefix = $text.Substring(0, $i + $p.Length); $text = $text.Substring($i + $p.Length) }
    }
    return [scriptblock]::Create("$prefix`n$script:TTCompatGuard`n$script:TTCompatFunctions`n$text")
}

# ---------------------------------------------------------------- Poste du technicien

function Export-TTCsv {
    # CSV lisible par Excel quelle que soit la version : UTF-8 AVEC BOM (PowerShell 7 l'omet par défaut)
    param([Parameter(Mandatory, ValueFromPipeline)][object]$InputObject, [Parameter(Mandatory)][string]$LiteralPath, [string]$Delimiter = ';')
    begin { $rows = New-Object System.Collections.Generic.List[object] }
    process { $rows.Add($InputObject) }
    end {
        $enc = if ($PSVersionTable.PSVersion.Major -ge 6) { 'utf8BOM' } else { 'UTF8' }
        $rows | Export-Csv -LiteralPath $LiteralPath -NoTypeInformation -Delimiter $Delimiter -Encoding $enc
    }
}

function Resolve-TTEncoding {
    # « Default » = ANSI en 5.1 mais UTF-8 en PowerShell 7 : on renvoie l'encodage voulu pour la version en cours
    param([string]$Name)
    if ($PSVersionTable.PSVersion.Major -ge 6) {
        switch -Regex ($Name) {
            '^(Default|ANSI)$' { return [Text.Encoding]::GetEncoding([Globalization.CultureInfo]::CurrentCulture.TextInfo.ANSICodePage) }
            '^UTF8$'           { return 'utf8BOM' }
            default            { return $Name }
        }
    }
    if ($Name -eq 'ANSI') { return 'Default' }
    return $Name
}

function Show-TTGrid {
    # Out-GridView si disponible (absent sur Server Core et Windows PowerShell sans interface), sinon tableau
    param([Parameter(ValueFromPipeline)][object]$InputObject, [string]$Title = 'TechToolbox', [switch]$PassThru)
    begin { $rows = New-Object System.Collections.Generic.List[object] }
    process { if ($null -ne $InputObject) { $rows.Add($InputObject) } }
    end {
        if ($rows.Count -eq 0) { return }
        $grid = Get-Command Out-GridView -ErrorAction SilentlyContinue
        $core = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Server\ServerLevels') -and
                -not (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Server\ServerLevels' -ErrorAction SilentlyContinue).'Server-Gui-Shell'
        if ($grid -and -not $core) {
            if ($PassThru) { return ($rows | Out-GridView -Title $Title -PassThru) }
            $rows | Out-GridView -Title $Title
            return
        }
        # Repli texte : sélection par numéros
        $i = 0
        $rows | ForEach-Object { $i++; $_ | Add-Member -NotePropertyName '#' -NotePropertyValue $i -Force -PassThru } |
            Format-Table -AutoSize | Out-Host
        if ($PassThru) {
            $sel = Read-Host 'Numéros à sélectionner (ex. 1,3) ou * pour tout'
            if ($sel -eq '*') { return $rows }
            $nums = @($sel -split '[,; ]+' | Where-Object { $_ -match '^\d+$' } | ForEach-Object { [int]$_ })
            return @($rows | Where-Object { $nums -contains $_.'#' })
        }
    }
}
