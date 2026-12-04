function Compare-TTUserGroup {
    <#
    .SYNOPSIS
        Compare les groupes de deux comptes : communs, seulement chez l'un, seulement chez l'autre.
    .DESCRIPTION
        Idéal avant « mêmes droits que » ou pour comprendre pourquoi un collègue a accès et pas l'autre.
        -Recursive compare aussi les groupes obtenus par imbrication.
    .EXAMPLE
        Compare-TTUserGroup marie.dupont paul.martin
    .EXAMPLE
        Compare-TTUserGroup marie.dupont paul.martin -Recursive | Where-Object Present -ne 'Les deux'
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory, Position = 0)][string]$Reference,
        [Parameter(Mandatory, Position = 1)][string]$Difference,
        [switch]$Recursive
    )
    Assert-TTADModule
    $get = {
        param($id)
        if ($Recursive) {
            $u = Get-ADUser $id -Properties tokenGroups
            @($u.tokenGroups | ForEach-Object { try { (Get-ADGroup -Identity "$_").Name } catch { } })
        } else {
            @(Get-ADPrincipalGroupMembership -Identity $id | Select-Object -ExpandProperty Name)
        }
    }
    $a = & $get $Reference
    $b = & $get $Difference
    $names = @($a + $b | Sort-Object -Unique)
    foreach ($n in $names) {
        $inA = $a -contains $n; $inB = $b -contains $n
        [PSCustomObject]@{
            Groupe  = $n
            Present = if ($inA -and $inB) { 'Les deux' } elseif ($inA) { "Seulement $Reference" } else { "Seulement $Difference" }
        }
    }
}

function Get-TTGroupMember {
    <#
    .SYNOPSIS
        Membres d'un groupe (imbrications comprises), avec état du compte, service et dernière connexion.
    .EXAMPLE
        Get-TTGroupMember GRP_Compta -Recursive | Export-Csv .\Compta.csv -NoTypeInformation -Delimiter ';' -Encoding UTF8
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)][Alias('Name')][string]$Identity, [switch]$Recursive)
    Assert-TTADModule
    Get-ADGroupMember -Identity $Identity -Recursive:$Recursive | ForEach-Object {
        $m = $_
        $info = switch ($m.objectClass) {
            'user'     { Get-ADUser $m.distinguishedName -Properties Enabled, Department, Title, LastLogonDate }
            'computer' { Get-ADComputer $m.distinguishedName -Properties Enabled, LastLogonDate, OperatingSystem }
            default    { $null }
        }
        [PSCustomObject]@{
            Groupe            = $Identity
            Nom               = $m.name
            Login             = $m.SamAccountName
            Type              = $m.objectClass
            Actif             = if ($info) { $info.Enabled } else { $null }
            Service           = if ($info -and $m.objectClass -eq 'user') { $info.Department } else { $null }
            DerniereConnexion = if ($info) { $info.LastLogonDate } else { $null }
        }
    } | Sort-Object Type, Nom
}

function Get-TTEmptyGroup {
    <#
    .SYNOPSIS
        Groupes sans aucun membre (candidats au ménage), hors groupes système.
    .EXAMPLE
        Get-TTEmptyGroup -SearchBase 'OU=Groupes'
    #>
    [CmdletBinding()]
    param([string]$SearchBase)
    Assert-TTADModule
    $p = @{ Filter = '*'; Properties = 'Members', 'whenCreated', 'whenChanged', 'Description', 'isCriticalSystemObject' }
    $sb = if ($SearchBase) { $SearchBase } else { (Get-TTConfig).AD.SearchBase }
    if ($sb) { $p.SearchBase = Resolve-TTOU $sb }
    Get-ADGroup @p | Where-Object { $_.Members.Count -eq 0 -and -not $_.isCriticalSystemObject -and $_.DistinguishedName -notmatch 'CN=Builtin,' } |
        Select-Object Name, GroupScope, GroupCategory, Description, whenCreated, whenChanged, DistinguishedName |
        Sort-Object whenChanged
}

function Find-TTComputer {
    <#
    .SYNOPSIS
        Retrouve un poste par un morceau de nom, de description (souvent le nom de l'utilisateur) ou de responsable.
    .EXAMPLE
        Find-TTComputer dupont
    .EXAMPLE
        Find-TTComputer PC0 -ResolveIP
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory, Position = 0)][string]$Search, [switch]$ResolveIP, [int]$First = 50)
    Assert-TTADModule
    $s = $Search -replace "'", "''"
    Get-ADComputer -Filter "Name -like '*$s*' -or Description -like '*$s*' -or ManagedBy -like '*$s*'" -Properties Description, OperatingSystem, LastLogonDate, ManagedBy, Enabled |
        Select-Object -First $First | ForEach-Object {
            [PSCustomObject]@{
                Nom               = $_.Name
                Description       = $_.Description
                Responsable       = if ($_.ManagedBy) { Get-TTCNFromDN $_.ManagedBy } else { $null }
                OS                = $_.OperatingSystem
                Actif             = $_.Enabled
                DerniereConnexion = $_.LastLogonDate
                IPv4              = if ($ResolveIP) { (Resolve-DnsName $_.DNSHostName -Type A -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress } else { $null }
                OU                = ($_.DistinguishedName -replace '^CN=(?:[^,\\]|\\.)+,', '')
            }
        }
}

function Get-TTOSReport {
    <#
    .SYNOPSIS
        Répartition des versions de Windows du parc (d'après l'AD) et postes à mettre à jour.
    .DESCRIPTION
        Traduit les numéros de build (22631 = 23H2, 26100 = 24H2…) et signale les versions
        inférieures au seuil OS.MinimumClientBuild de la configuration, et Windows 10 (fin de support).
        Seuls les ordinateurs actifs connectés depuis -ActiveSinceDays sont comptés.
    .EXAMPLE
        Get-TTOSReport
    .EXAMPLE
        Get-TTOSReport -Detail | Where-Object AMettreAJour
    #>
    [CmdletBinding()]
    param([string]$SearchBase, [int]$ActiveSinceDays = 60, [switch]$Detail)
    Assert-TTADModule
    $cfg = Get-TTConfig
    $names = $cfg.OS.BuildNames
    $min = [int]$cfg.OS.MinimumClientBuild
    $p = @{ Filter = "Enabled -eq 'True'"; Properties = 'OperatingSystem', 'OperatingSystemVersion', 'LastLogonDate' }
    $sb = if ($SearchBase) { $SearchBase } else { $cfg.AD.SearchBase }
    if ($sb) { $p.SearchBase = Resolve-TTOU $sb }
    $since = (Get-Date).AddDays(-$ActiveSinceDays)
    $rows = Get-ADComputer @p | Where-Object { $_.LastLogonDate -ge $since } | ForEach-Object {
        $build = if ($_.OperatingSystemVersion -match '\((\d+)\)') { [int]$Matches[1] } else { $null }
        $isClient = $_.OperatingSystem -match 'Windows (10|11)'
        $label = if ($build -and $names.ContainsKey("$build") -and $isClient) { $names["$build"] } else { '' }
        [PSCustomObject]@{
            Nom          = $_.Name
            OS           = $_.OperatingSystem
            Build        = $build
            Version      = $label
            AMettreAJour = ($isClient -and ($_.OperatingSystem -match 'Windows 10' -or ($build -and $build -lt $min)))
            DerniereConnexion = $_.LastLogonDate
        }
    }
    if ($Detail) { return $rows | Sort-Object OS, Build, Nom }
    $total = @($rows).Count
    $rows | Group-Object OS, Version | ForEach-Object {
        [PSCustomObject]@{
            OS           = $_.Group[0].OS
            Version      = $_.Group[0].Version
            Postes       = $_.Count
            Pourcent     = if ($total) { [math]::Round($_.Count / $total * 100, 1) } else { 0 }
            AMettreAJour = $_.Group[0].AMettreAJour
        }
    } | Sort-Object Postes -Descending
}
