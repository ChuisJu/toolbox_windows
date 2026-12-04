function Invoke-TTFleetReport {
    <#
    .SYNOPSIS
        Inventaire d'un parc complet : fiches, disques, redémarrages en attente, administrateurs locaux.
    .DESCRIPTION
        Cibles au choix : liste de noms, fichier texte (un poste par ligne) ou OU Active Directory.
        Produit un rapport HTML et un CSV par section dans le dossier des rapports,
        avec la liste des postes injoignables.
    .EXAMPLE
        Invoke-TTFleetReport -Path C:\TP\postes.txt
    .EXAMPLE
        Invoke-TTFleetReport -SearchBase 'OU=Postes,DC=corp,DC=local' -IncludeLocalAdmin
    #>
    [CmdletBinding(DefaultParameterSetName = 'Name')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Name')][string[]]$ComputerName,
        [Parameter(Mandatory, ParameterSetName = 'File')][string]$Path,
        [Parameter(Mandatory, ParameterSetName = 'OU')][string]$SearchBase,
        [Parameter(ParameterSetName = 'OU')][int]$ActiveSinceDays = 30,
        [switch]$IncludeLocalAdmin,
        [switch]$IncludeSoftware,
        [pscredential]$Credential,
        [switch]$NoOpen
    )
    switch ($PSCmdlet.ParameterSetName) {
        'File' { $ComputerName = Get-Content -LiteralPath $Path | ForEach-Object { $_.Trim() } | Where-Object { $_ -and -not $_.StartsWith('#') } }
        'OU' {
            Assert-TTADModule
            $since = (Get-Date).AddDays(-$ActiveSinceDays)
            $ComputerName = Get-ADComputer -Filter "Enabled -eq 'True'" -SearchBase (Resolve-TTOU $SearchBase) -Properties LastLogonDate |
                Where-Object { $_.LastLogonDate -ge $since } | Select-Object -ExpandProperty Name
        }
    }
    $ComputerName = @($ComputerName | Sort-Object -Unique)
    if ($ComputerName.Count -eq 0) { Write-Warning 'Aucun poste à traiter.'; return }
    Write-Host "Inventaire de $($ComputerName.Count) poste(s)..." -ForegroundColor Cyan

    $fiches = @(Get-TTComputerReport -ComputerName $ComputerName -Credential $Credential)
    $ok = @($fiches.ComputerName)
    $ko = @($ComputerName | Where-Object { $ok -notcontains $_ -and $ok -notcontains ($_ -split '\.')[0] }) |
        ForEach-Object { [PSCustomObject]@{ ComputerName = $_; Resultat = 'KO'; Detail = 'Injoignable (éteint, WinRM fermé ou droits insuffisants)' } }

    $sections = [ordered]@{
        'Postes en alerte'   = @($fiches | Where-Object Alertes | Select-Object ComputerName, Utilisateur, Modele, Version, UptimeJours, LibrePct, Alertes)
        'Inventaire complet' = $fiches
        'Disques'            = @(Get-TTDiskSpace -ComputerName $ok -Credential $Credential | Where-Object Resultat -ne 'OK')
        'Postes injoignables' = $ko
    }
    if ($IncludeLocalAdmin) { $sections['Administrateurs locaux non autorisés'] = @(Get-TTLocalAdmin -ComputerName $ok -Credential $Credential | Where-Object { -not $_.Autorise }) }
    if ($IncludeSoftware)   { $sections['Logiciels'] = @(Get-TTInstalledSoftware -ComputerName $ok -Credential $Credential | Select-Object ComputerName, Nom, Version, Editeur) }

    $html = Export-TTReport -Title "Inventaire du parc - $($ComputerName.Count) postes" -Sections $sections -BaseName 'Parc' -Open:(-not $NoOpen)
    Write-TTLog -Level Action -Message "Inventaire du parc : $($ok.Count) OK, $($ko.Count) injoignables" -Target $html
    [PSCustomObject]@{ Postes = $ComputerName.Count; Joignables = $ok.Count; Injoignables = $ko.Count; EnAlerte = $sections['Postes en alerte'].Count; Rapport = $html }
}
