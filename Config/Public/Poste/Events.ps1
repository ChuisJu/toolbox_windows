function Get-TTRestartHistory {
    <#
    .SYNOPSIS
        Historique des arrêts et redémarrages, avec l'explication (qui, pourquoi, propre ou non).
    .EXAMPLE
        Get-TTRestartHistory -Days 30
    .EXAMPLE
        Get-TTRestartHistory -ComputerName PC07 | Format-Table -Wrap
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [int]$Days = 14,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            param($Days)
            $f = @{ LogName = 'System'; Id = 41, 1074, 6005, 6006, 6008; StartTime = (Get-Date).AddDays(-$Days) }
            Get-WinEvent -FilterHashtable $f -ErrorAction SilentlyContinue | ForEach-Object {
                $detail = switch ($_.Id) {
                    41   { 'Redémarrage sans arrêt propre (coupure, écran bleu, bouton maintenu)' }
                    1074 { 'Demandé par {0} via {1} - {2}' -f $_.Properties[6].Value, (Split-Path $_.Properties[0].Value -Leaf), $_.Properties[2].Value }
                    6005 { 'Démarrage du journal (démarrage du poste)' }
                    6006 { 'Arrêt propre' }
                    6008 { 'Arrêt inattendu' }
                }
                [PSCustomObject]@{
                    ComputerName = $env:COMPUTERNAME
                    Date         = $_.TimeCreated
                    Id           = $_.Id
                    Type         = switch ($_.Id) { 41 { 'KO' } 6008 { 'KO' } 1074 { 'Arrêt demandé' } 6005 { 'Démarrage' } 6006 { 'Arrêt' } }
                    Detail       = $detail
                }
            }
        }
        Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $Days -Credential $Credential
    }
}

function Get-TTAppCrash {
    <#
    .SYNOPSIS
        Plantages et blocages d'applications, regroupés par application.
    .EXAMPLE
        Get-TTAppCrash -Days 7
    .EXAMPLE
        Get-TTAppCrash -ComputerName PC07 -Detail
    #>
    [CmdletBinding()]
    param(
        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('Name', 'CN')][string[]]$ComputerName = $env:COMPUTERNAME,
        [int]$Days = 7,
        [switch]$Detail,
        [pscredential]$Credential
    )
    begin { $all = New-Object System.Collections.Generic.List[string] }
    process { foreach ($c in $ComputerName) { $all.Add($c) } }
    end {
        $sb = {
            param($Days)
            Get-WinEvent -FilterHashtable @{ LogName = 'Application'; Id = 1000, 1002; StartTime = (Get-Date).AddDays(-$Days) } -ErrorAction SilentlyContinue |
                ForEach-Object {
                    [PSCustomObject]@{
                        ComputerName = $env:COMPUTERNAME
                        Date         = $_.TimeCreated
                        Type         = if ($_.Id -eq 1000) { 'Plantage' } else { 'Ne répond plus' }
                        Application  = $_.Properties[0].Value
                        Version      = $_.Properties[1].Value
                        Module       = if ($_.Id -eq 1000) { $_.Properties[3].Value } else { '' }
                    }
                }
        }
        $events = Invoke-TTCommand -ComputerName $all -ScriptBlock $sb -ArgumentList $Days -Credential $Credential
        if ($Detail) { return $events }
        $events | Group-Object ComputerName, Application | ForEach-Object {
            $last = $_.Group | Sort-Object Date -Descending | Select-Object -First 1
            [PSCustomObject]@{
                ComputerName = $last.ComputerName
                Application  = $last.Application
                Nombre       = $_.Count
                Dernier      = $last.Date
                Modules      = ($_.Group.Module | Where-Object { $_ } | Sort-Object -Unique) -join ', '
            }
        } | Sort-Object Nombre -Descending
    }
}
