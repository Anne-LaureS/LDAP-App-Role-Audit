<#
.SYNOPSIS
    Contrôle que les rôles d'un audit LDAP respectent la convention de nommage
    <Préfixe application>-<Fonction>, et calcule le taux de conformité.

.DESCRIPTION
    Un intitulé de rôle qui ne dit ni l'application ni la fonction complique la recertification
    (le valideur ne sait pas ce qu'il approuve) et favorise les rôles alibis. Pour chaque rôle du
    CSV produit par Get-LdapAppRoleAudit.ps1, le script vérifie :

      Préfixe      le rôle commence par le nom de son application, ou par le code court déclaré
                   dans le dictionnaire de correspondance (naming-convention.json) ;
      Fonction     la partie après le préfixe est une fonction reconnue (Admin, Validateur…) ;
      Historique   le nom contient un marqueur « Legacy » : rôle d'un ancien système, à retirer
                   ou à renommer ;
      Test         le nom contient un marqueur « Test » : rôle de test, à supprimer en production ;
      Description  la description métier est renseignée.

    Pour chaque écart de préfixe ou de fonction, un nom conforme est suggéré. La sortie liste
    tous les rôles, conformes ou non, et le résumé donne le taux de conformité.

    Aucun accès à l'annuaire : pur traitement CSV/JSON, utilisable sous Windows, Linux ou macOS.

.PARAMETER AuditCsv
    CSV d'audit (colonnes : Application, Role, RoleDescription).

.PARAMETER ConventionJson
    Convention de nommage (naming-convention.json par défaut).

.PARAMETER OutputCsv
    Rapport de conformité, une ligne par rôle.

.EXAMPLE
    .\Test-RoleNamingConvention.ps1 -AuditCsv .\LDAP_Applications_Roles_Audit.csv
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$AuditCsv,

    [string]$ConventionJson = (Join-Path $PSScriptRoot 'naming-convention.json'),

    [string]$OutputCsv = 'Naming_Convention_Report.csv'
)

foreach ($f in $AuditCsv, $ConventionJson) {
    if (-not (Test-Path $f)) { Write-Host "Fichier introuvable : $f" -ForegroundColor Red; exit 1 }
}

$csvEncoding = if ($PSVersionTable.PSVersion.Major -ge 6) { 'utf8BOM' } else { 'UTF8' }

function Get-OrdinalSorted {
    # Tri ordinal sans casse, identique sous Windows PowerShell 5.1 et PowerShell 7 : Sort-Object
    # compare les chaînes selon la culture, et les deux versions ne classent pas pareil « IT-Standard » et
    # « ITSM-… » (NLS contre ICU). Le fichier produit doit être le même partout.
    # $Keys est lu dans le comparateur (bloc de script), ce que l'analyse statique ne voit pas.
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSReviewUnusedParameter', 'Keys')]
    param([object[]]$Rows, [string[]]$Keys)
    $list = [System.Collections.Generic.List[object]]::new()
    foreach ($r in $Rows) { $list.Add($r) }
    $list.Sort([Comparison[object]] {
        param($x, $y)
        foreach ($k in $Keys) { $c = [string]::Compare("$($x.$k)", "$($y.$k)", [StringComparison]::OrdinalIgnoreCase); if ($c -ne 0) { return $c } }
        0
    })
    , $list.ToArray()
}
$conv = Get-Content $ConventionJson -Raw -Encoding UTF8 | ConvertFrom-Json
$prefixOf = @{}
foreach ($p in $conv.PrefixDictionary.PSObject.Properties) { $prefixOf[$p.Name] = $p.Value }
$allowed = @($conv.AllowedFunctions)

$roles = @(Import-Csv $AuditCsv | Where-Object { $_.Role })
Write-Host "Rôles contrôlés : $($roles.Count)"
# Noms existants, pour ne pas suggérer un nom déjà pris (cas d'un rôle historique doublon).
$existing = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($r in $roles) { [void]$existing.Add($r.Role) }

$report = foreach ($row in $roles) {
    $app = $row.Application
    $role = $row.Role
    $prefixes = @($app) + @($(if ($prefixOf.ContainsKey($app)) { $prefixOf[$app] }))
    $issues = [System.Collections.Generic.List[string]]::new()

    # Préfixe : le plus long préfixe admis qui ouvre le nom du rôle.
    $prefix = $prefixes | Sort-Object Length -Descending |
        Where-Object { $role.StartsWith("$_-", [StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1
    $function = if ($prefix) { $role.Substring($prefix.Length + 1) } else { ($role -split '-')[-1] }
    if (-not $prefix) { $issues.Add("Préfixe : attendu « $($prefixes -join ' » ou « ')-… »") }

    # Marqueurs : rôle historique ou de test (contrôlés avant la fonction, qu'ils masquent).
    $parts = $function -split '-'
    $legacy = @($parts | Where-Object { $_ -in $conv.LegacyMarkers })
    $test   = @(($role -split '-') | Where-Object { $_ -in $conv.TestMarkers })
    if ($legacy) { $issues.Add('Rôle historique (Legacy) : à retirer ou à renommer') }
    if ($test)   { $issues.Add('Rôle de test : à supprimer en production') }
    $core = @($parts | Where-Object { $_ -notin $conv.LegacyMarkers }) -join '-'
    if ($core -notin $allowed -and -not $test) { $issues.Add("Fonction « $core » non reconnue") }

    if (-not $row.RoleDescription) { $issues.Add('Description métier absente') }

    $short = if ($prefixOf.ContainsKey($app)) { $prefixOf[$app] } else { $app }
    $target = "$short-$core"
    $suggestion = if ($test -or $core -notin $allowed -or -not ($legacy -or -not $prefix)) { '' }
                  elseif ($existing.Contains($target)) { "Fusionner dans $target (existe déjà)" }
                  else { $target }

    [PSCustomObject]@{
        Application     = $app
        Role            = $role
        Compliant       = if ($issues.Count) { 'Non' } else { 'Oui' }
        Issues          = $issues -join ' ; '
        SuggestedName   = $suggestion
        RoleDescription = $row.RoleDescription
    }
}

(Get-OrdinalSorted $report Compliant, Application, Role) | Export-Csv $OutputCsv -NoTypeInformation -Encoding $csvEncoding

$ok = @($report | Where-Object Compliant -eq 'Oui').Count
$rate = if ($report.Count) { [math]::Round(100 * $ok / $report.Count, 1) } else { 0 }
Write-Host ""
Write-Host "=== Conformité à la convention : $ok / $($report.Count) rôles ($rate %) -> $OutputCsv ===" -ForegroundColor $(if ($rate -eq 100) { 'Green' } else { 'Yellow' })
$report | Where-Object Compliant -eq 'Non' | ForEach-Object {
    Write-Host ("  {0,-20} {1,-28} {2}" -f $_.Application, $_.Role, $_.Issues)
}
