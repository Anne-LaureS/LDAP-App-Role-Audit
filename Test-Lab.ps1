<#
.SYNOPSIS
    Lance l'audit contre le lab Active Directory (DC1.society.local) : applications modélisées
    en OU avec groupes-rôles imbriqués (member/ou, pas uniqueMember/cn).

.NOTES
    Popup 1 (identifiant) : SOCIETY\Administrateur
    Popup 2 (applications) : CRM / ERP / SIRH / Comptabilite / RH / Juridique / Marketing / Support-N3

    Connexion chiffrée LDAPS (port 636) : le DC a un certificat délivré par l'autorité du lab
    (society-DC1-CA), reconnue par le poste qui lance l'audit.
#>

& (Join-Path $PSScriptRoot "Get-LdapAppRoleAudit.ps1") `
    -LdapServer "DC1.society.local" `
    -Port 636 `
    -BaseDN "OU=Applications,DC=society,DC=local" `
    -AppObjectClass "organizationalUnit" `
    -AppNameAttribute "ou" `
    -RoleObjectClass "group" `
    -MemberAttribute "member" `
    -OutputCsv (Join-Path $PSScriptRoot "LDAP_Applications_Roles_Audit.csv")
