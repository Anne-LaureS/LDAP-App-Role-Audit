<#
.SYNOPSIS
    Rattache chaque rôle d'un audit LDAP à une famille de rôles RBAC (Administration,
    Approbation, Exécution financière…) et à un niveau de privilège.

.DESCRIPTION
    Lit le CSV produit par Get-LdapAppRoleAudit.ps1 et, pour chaque rôle, cherche dans son nom
    et sa description les mots-clés des familles de role-families.json. Le rôle est rattaché à
    la première famille trouvée (l'ordre du fichier compte), comme le prévoit un modèle RBAC :
    un rôle technique = une famille.

    Le rattachement est une PROPOSITION, à confirmer par le propriétaire de l'application.
    Un rôle qui ne correspond à aucune famille est marqué « Non classé » : il n'est pas ignoré,
    il est remonté pour qualification (et les mots-clés sont complétés si besoin).

    Aucun accès à l'annuaire : pur traitement CSV/JSON, utilisable sous Windows, Linux ou macOS.

.PARAMETER AuditCsv
    CSV d'audit (colonnes : Application, Role, RoleDescription, MemberCount).

.PARAMETER FamiliesJson
    Référentiel des familles (role-families.json par défaut).

.PARAMETER OutputCsv
    Rattachement proposé, une ligne par rôle.

.EXAMPLE
    .\Get-RoleFamilyMapping.ps1 -AuditCsv .\LDAP_Applications_Roles_Audit.csv
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$AuditCsv,

    [string]$FamiliesJson = (Join-Path $PSScriptRoot 'role-families.json'),

    [string]$OutputCsv = 'Role_Family_Mapping.csv'
)

foreach ($f in $AuditCsv, $FamiliesJson) {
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
function ConvertTo-MatchText([string]$Text) {
    # « Rôle Back-office Trésorerie » -> « role back office tresorerie » : minuscules, sans
    # accents, CamelCase et tirets séparés.
    if (-not $Text) { return '' }
    $Text = $Text -creplace '([a-z])([A-Z])', '$1 $2' -replace '[_\-/]', ' '
    $sb = [System.Text.StringBuilder]::new()
    foreach ($ch in $Text.Normalize([Text.NormalizationForm]::FormD).ToCharArray()) {
        if ([Globalization.CharUnicodeInfo]::GetUnicodeCategory($ch) -ne [Globalization.UnicodeCategory]::NonSpacingMark) { [void]$sb.Append($ch) }
    }
    return $sb.ToString().ToLowerInvariant()
}

$families = (Get-Content $FamiliesJson -Raw -Encoding UTF8 | ConvertFrom-Json).Families
$roles = @(Import-Csv $AuditCsv | Where-Object { $_.Role })
Write-Host "Rôles chargés : $($roles.Count) ; familles : $($families.Count)"

$mapping = foreach ($row in $roles) {
    $text = ConvertTo-MatchText "$($row.Role) $($row.RoleDescription)"
    $found = $null; $keyword = ''
    foreach ($fam in $families) {
        foreach ($kw in $fam.Keywords) {
            # Le mot-clé doit commencer un mot : « admin » trouve « administrateur », pas « badminton ».
            if ($text -match ('(^|[^a-z0-9])' + [regex]::Escape($kw))) { $found = $fam; $keyword = $kw; break }
        }
        if ($found) { break }
    }
    [PSCustomObject]@{
        Application     = $row.Application
        Role            = $row.Role
        RoleDescription = $row.RoleDescription
        MemberCount     = $row.MemberCount
        Family          = if ($found) { $found.Family } else { 'Non classé' }
        PrivilegeLevel  = if ($found) { $found.PrivilegeLevel } else { 'À qualifier' }
        MatchedKeyword  = $keyword
        Status          = if ($found) { 'Proposé' } else { 'À qualifier' }
    }
}

(Get-OrdinalSorted $mapping Application, Role) | Export-Csv $OutputCsv -NoTypeInformation -Encoding $csvEncoding

Write-Host ""
Write-Host "=== Rattachement proposé -> $OutputCsv ===" -ForegroundColor Green
$order = @{}; $i = 0; foreach ($fam in $families) { $order[$fam.Family] = $i++ }
$mapping | Group-Object Family | Sort-Object { if ($order.ContainsKey($_.Name)) { $order[$_.Name] } else { 99 } } |
    ForEach-Object { Write-Host ("  {0,-38} {1,3} rôle(s)" -f $_.Name, $_.Count) }
$unclassified = @($mapping | Where-Object Family -eq 'Non classé')
if ($unclassified) {
    Write-Host "Non classés, à qualifier par le propriétaire : $(($unclassified | ForEach-Object { "$($_.Application)/$($_.Role)" }) -join ', ')" -ForegroundColor Yellow
}
