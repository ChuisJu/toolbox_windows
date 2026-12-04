function Find-TTUser {
    <#
    .SYNOPSIS
        Recherche souple : un morceau de nom, prénom, login, mail ou téléphone.
    .EXAMPLE
        Find-TTUser dup
    .EXAMPLE
        Find-TTUser 4567 | Get-TTUser
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory, Position = 0)][string]$Search, [int]$First = 25)
    Assert-TTADModule
    $s = $Search -replace "'", "''"
    $f = "Name -like '*$s*' -or SamAccountName -like '*$s*' -or GivenName -like '*$s*' -or Surname -like '*$s*' -or mail -like '*$s*' -or telephoneNumber -like '*$s*'"
    $p = @{ Filter = $f; Properties = 'Department', 'Title', 'Enabled', 'mail' }
    $base = (Get-TTConfig).AD.SearchBase
    if ($base) { $p.SearchBase = Resolve-TTOU $base }
    Get-ADUser @p | Select-Object -First $First Name, SamAccountName, Department, Title, Enabled, mail
}

function Get-TTUser {
    <#
    .SYNOPSIS
        Fiche de support d'un compte : état, verrouillage, mot de passe, dernière connexion, groupes, et diagnostic.
    .DESCRIPTION
        Interroge le PDC (référence des verrouillages et des mots de passe).
        La colonne Diagnostic résume ce qui empêche l'utilisateur de se connecter.
    .EXAMPLE
        Get-TTUser julie.bernard
    .EXAMPLE
        Find-TTUser dup | Get-TTUser | Format-List
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('SamAccountName')][string[]]$Identity)
    begin {
        Assert-TTADModule
        $pdc = Get-TTPdc
        $warnDays = [int](Get-TTConfig).Thresholds.PasswordExpiryDays
        $props = 'DisplayName', 'Enabled', 'LockedOut', 'PasswordExpired', 'PasswordLastSet', 'PasswordNeverExpires', 'LastLogonDate',
                 'BadLogonCount', 'LastBadPasswordAttempt', 'AccountExpirationDate', 'Department', 'Title', 'Manager', 'MemberOf',
                 'msDS-UserPasswordExpiryTimeComputed', 'whenCreated', 'mail', 'Description', 'telephoneNumber', 'CannotChangePassword'
    }
    process {
        foreach ($id in $Identity) {
            try { $u = Get-ADUser -Identity $id -Server $pdc -Properties $props -ErrorAction Stop }
            catch {
                Write-Warning "Compte '$id' introuvable. Suggestions :"
                Find-TTUser $id -First 10 | Format-Table Name, SamAccountName, Department -AutoSize | Out-Host
                continue
            }
            $raw = $u.'msDS-UserPasswordExpiryTimeComputed'
            $expire = if ($u.PasswordNeverExpires -or -not $raw -or $raw -eq 0 -or $raw -ge 9223372036854775807) { $null } else { [datetime]::FromFileTime($raw) }
            $diag = @()
            if (-not $u.Enabled) { $diag += 'Compte désactivé' }
            if ($u.LockedOut) { $diag += 'Compte verrouillé' }
            if ($u.PasswordExpired) { $diag += 'Mot de passe expiré' }
            elseif ($expire -and $expire -lt (Get-Date).AddDays($warnDays)) { $diag += "Mot de passe expire le $($expire.ToString('dd/MM HH:mm'))" }
            if ($u.AccountExpirationDate -and $u.AccountExpirationDate -lt (Get-Date)) { $diag += 'Compte expiré' }
            if (-not $u.PasswordLastSet -and $u.Enabled) { $diag += 'Doit changer son mot de passe à la connexion' }
            [PSCustomObject]@{
                Nom              = $u.Name
                Login            = $u.SamAccountName
                UPN              = $u.UserPrincipalName
                Mail             = $u.mail
                Service          = $u.Department
                Fonction         = $u.Title
                Responsable      = if ($u.Manager) { Get-TTCNFromDN $u.Manager } else { $null }
                Actif            = $u.Enabled
                Verrouille       = $u.LockedOut
                EchecsMdp        = $u.BadLogonCount
                DernierEchec     = $u.LastBadPasswordAttempt
                MdpChangeLe      = $u.PasswordLastSet
                MdpExpireLe      = if ($u.PasswordNeverExpires) { 'Jamais' } else { $expire }
                DerniereConnexion = $u.LastLogonDate
                CompteExpireLe   = $u.AccountExpirationDate
                CreeLe           = $u.whenCreated
                OU               = ($u.DistinguishedName -replace '^CN=(?:[^,\\]|\\.)+,', '')
                Groupes          = (($u.MemberOf | ForEach-Object { Get-TTCNFromDN $_ }) | Sort-Object) -join ', '
                Description      = $u.Description
                Diagnostic       = if ($diag) { $diag -join ' | ' } else { 'OK' }
            }
            Write-TTLog -Message 'Consultation du compte' -Target $u.SamAccountName
        }
    }
}

function Unlock-TTUser {
    <#
    .SYNOPSIS
        Déverrouille un compte, ou tous les comptes verrouillés (sélection dans une fenêtre).
    .EXAMPLE
        Unlock-TTUser julie.bernard
    .EXAMPLE
        Unlock-TTUser -All -Select
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'One')]
    param(
        [Parameter(Mandatory, Position = 0, ParameterSetName = 'One', ValueFromPipeline, ValueFromPipelineByPropertyName)][Alias('SamAccountName', 'Login')][string[]]$Identity,
        [Parameter(Mandatory, ParameterSetName = 'All')][switch]$All,
        [Parameter(ParameterSetName = 'All')][switch]$Select
    )
    begin { Assert-TTADModule; $pdc = Get-TTPdc }
    process {
        $targets = if ($All) {
            $l = @(Search-ADAccount -LockedOut -UsersOnly -Server $pdc)
            if ($Select -and $l) { $l = @($l | Select-Object Name, SamAccountName, LastLogonDate | Out-GridView -Title 'Comptes à déverrouiller' -PassThru) }
            $l.SamAccountName
        } else { $Identity }
        foreach ($t in $targets) {
            if ($PSCmdlet.ShouldProcess($t, 'Déverrouiller')) {
                try {
                    Unlock-ADAccount -Identity $t -Server $pdc -ErrorAction Stop
                    Write-TTLog -Level Action -Target $t -Message 'Compte déverrouillé'
                    [PSCustomObject]@{ Login = $t; Resultat = 'OK' }
                } catch {
                    Write-TTLog -Level Error -Target $t -Message $_.Exception.Message
                    [PSCustomObject]@{ Login = $t; Resultat = 'KO' }
                }
            }
        }
    }
}

function Reset-TTUserPassword {
    <#
    .SYNOPSIS
        Réinitialise un mot de passe : généré automatiquement (ou saisi), changement imposé, déverrouillage.
    .DESCRIPTION
        Le mot de passe généré est affiché une seule fois et peut être copié dans le presse-papiers.
        Il n'est jamais écrit dans le journal.
    .EXAMPLE
        Reset-TTUserPassword julie.bernard -ToClipboard
    .EXAMPLE
        Reset-TTUserPassword julie.bernard -Password (Read-Host -AsSecureString)
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)][Alias('SamAccountName', 'Login')][string]$Identity,
        [securestring]$Password,
        [switch]$NoChangeAtLogon,
        [switch]$NoUnlock,
        [switch]$ToClipboard
    )
    Assert-TTADModule
    $pdc = Get-TTPdc
    $u = Get-ADUser -Identity $Identity -Server $pdc -ErrorAction Stop
    $plain = $null
    if (-not $Password) { $plain = New-TTPassword; $Password = ConvertTo-SecureString $plain -AsPlainText -Force }
    if (-not $PSCmdlet.ShouldProcess($u.SamAccountName, 'Réinitialiser le mot de passe')) { return }
    Set-ADAccountPassword -Identity $u -Server $pdc -Reset -NewPassword $Password -ErrorAction Stop
    if (-not $NoChangeAtLogon) { Set-ADUser -Identity $u -Server $pdc -ChangePasswordAtLogon $true }
    if (-not $NoUnlock) { Unlock-ADAccount -Identity $u -Server $pdc }
    Write-TTLog -Level Action -Target $u.SamAccountName -Message ("Mot de passe réinitialisé (changement imposé : {0})" -f (-not $NoChangeAtLogon))
    if ($plain) {
        if ($ToClipboard) { Set-Clipboard -Value $plain; Write-Host 'Mot de passe copié dans le presse-papiers.' -ForegroundColor Green }
        else { Write-Host "Mot de passe temporaire de $($u.SamAccountName) : " -NoNewline; Write-Host $plain -ForegroundColor Yellow }
    }
    [PSCustomObject]@{ Login = $u.SamAccountName; Reinitialise = $true; ChangementImpose = (-not $NoChangeAtLogon); Deverrouille = (-not $NoUnlock) }
}

function Find-TTLockoutSource {
    <#
    .SYNOPSIS
        Trouve le poste à l'origine des verrouillages (événement 4740 sur le PDC).
    .DESCRIPTION
        Le poste indiqué utilise un ancien mot de passe : lecteur réseau, tâche planifiée,
        service, smartphone (messagerie), session RDP restée ouverte, Gestionnaire d'identification.
        Nécessite le droit de lire le journal Sécurité du PDC.
    .EXAMPLE
        Find-TTLockoutSource julie.bernard -Hours 48
    .EXAMPLE
        Find-TTLockoutSource -Hours 4
    #>
    [CmdletBinding()]
    param([Parameter(Position = 0)][string]$Identity, [int]$Hours = 24, [switch]$AllDomainControllers)
    Assert-TTADModule
    $servers = if ($AllDomainControllers) { (Get-ADDomainController -Filter *).HostName } else { @(Get-TTPdc) }
    $since = (Get-Date).AddHours(-$Hours)
    $sam = if ($Identity) { (Get-ADUser $Identity).SamAccountName } else { $null }
    foreach ($s in $servers) {
        try {
            Get-WinEvent -ComputerName $s -FilterHashtable @{ LogName = 'Security'; Id = 4740; StartTime = $since } -ErrorAction Stop |
                Where-Object { -not $sam -or $_.Properties[0].Value -eq $sam } |
                ForEach-Object {
                    [PSCustomObject]@{
                        Date        = $_.TimeCreated
                        Compte      = $_.Properties[0].Value
                        PosteSource = $_.Properties[1].Value
                        DC          = $s
                    }
                }
        } catch {
            if ($_.Exception.Message -match 'No events|Aucun événement') { continue }
            Write-TTLog -Level Warning -Target $s -Message "Lecture du journal Sécurité impossible : $($_.Exception.Message)"
        }
    }
}
