function Get-TTHelp {
    <#
    .SYNOPSIS
        Aide de la boîte à outils : commandes par thème, recettes de dépannage, recherche, aide d'une commande.
    .DESCRIPTION
        Sans paramètre : sommaire des commandes par thème, avec une ligne de description.
        -Command  : aide détaillée et exemples d'une commande.
        -Search   : commandes dont le nom ou la description contient le mot cherché.
        -Recipes  : « recettes » de dépannage (symptôme -> commandes dans l'ordre).
        -Topic    : thème du sommaire (Réseau, AD, Profils...).
        Voir aussi : Get-Help about_TechToolbox
    .EXAMPLE
        Get-TTHelp
    .EXAMPLE
        Get-TTHelp Test-TTFolderAccess
    .EXAMPLE
        Get-TTHelp -Search imprimante
    .EXAMPLE
        Get-TTHelp -Recipes
    #>
    [CmdletBinding(DefaultParameterSetName = 'Summary')]
    param(
        [Parameter(Position = 0, ParameterSetName = 'Command')][string]$Command,
        [Parameter(ParameterSetName = 'Command')][switch]$Full,
        [Parameter(ParameterSetName = 'Search')][string]$Search,
        [Parameter(ParameterSetName = 'Recipes')][switch]$Recipes,
        [Parameter(ParameterSetName = 'Summary')][string]$Topic
    )
    $synopsis = { param($n) try { ((Get-Help $n -ErrorAction Stop).Synopsis -replace '\s+', ' ').Trim() } catch { '' } }

    switch ($PSCmdlet.ParameterSetName) {
        'Command' {
            if (-not (Get-Command $Command -Module TechToolbox -ErrorAction SilentlyContinue)) {
                Write-Warning "« $Command » n'est pas une commande TechToolbox. Recherche :"
                return Get-TTHelp -Search ($Command -replace '^\w+-TT', '')
            }
            if ($Full) { Get-Help $Command -Full } else { Get-Help $Command -Detailed }
            return
        }
        'Search' {
            $found = foreach ($cat in $script:TTCatalog.Keys) {
                foreach ($n in $script:TTCatalog[$cat]) {
                    $h = Get-Help $n -ErrorAction SilentlyContinue
                    $text = "$n $cat $($h.Synopsis) $(($h.Description | Out-String)) $($script:TTKeywords[$n])"
                    if ($text -match [regex]::Escape($Search)) { [PSCustomObject]@{ Theme = $cat; Commande = $n; Description = (& $synopsis $n) } }
                }
            }
            if (-not $found) { Write-Host "Aucune commande ne parle de « $Search »." -ForegroundColor Yellow; return }
            return $found
        }
        'Recipes' {
            foreach ($r in $script:TTRecipes.Keys) {
                Write-Host "`n■ $r" -ForegroundColor Yellow
                $i = 0
                foreach ($step in $script:TTRecipes[$r]) {
                    $i++
                    Write-Host ("  {0}. {1}" -f $i, $step[0])
                    Write-Host ("     {0}" -f $step[1]) -ForegroundColor Cyan
                }
            }
            Write-Host ''
            return
        }
        default {
            Write-Host ''
            Write-Host ' TechToolbox - boîte à outils du technicien' -ForegroundColor Cyan
            Write-Host ' ------------------------------------------' -ForegroundColor DarkCyan
            Write-Host ' tt                       menu interactif (aucune syntaxe à connaître)'
            Write-Host ' Get-TTHelp <commande>    aide détaillée et exemples'
            Write-Host ' Get-TTHelp -Search mot   trouver la bonne commande'
            Write-Host ' Get-TTHelp -Recipes      que faire pour tel symptôme'
            Write-Host ' Get-Help about_TechToolbox   principes, configuration, droits'
            $cats = if ($Topic) { @($script:TTCatalog.Keys | Where-Object { $_ -like "*$Topic*" }) } else { @($script:TTCatalog.Keys) }
            foreach ($cat in $cats) {
                Write-Host "`n $cat" -ForegroundColor Yellow
                foreach ($n in $script:TTCatalog[$cat]) {
                    Write-Host ('   {0,-24}' -f $n) -ForegroundColor Cyan -NoNewline
                    Write-Host (& $synopsis $n)
                }
            }
            Write-Host "`n Toutes les commandes « poste » acceptent -ComputerName (plusieurs postes) et -Credential." -ForegroundColor DarkGray
            Write-Host " Toutes les commandes qui modifient quelque chose acceptent -WhatIf (simulation) et -Confirm.`n" -ForegroundColor DarkGray
        }
    }
}
