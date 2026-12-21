# 🔍 LDAP App/Role Audit

![PowerShell](https://img.shields.io/badge/PowerShell-5391FE?style=for-the-badge&logo=powershell&logoColor=white)
![LDAP](https://img.shields.io/badge/LDAP-IAM%20Audit-0d1117?style=for-the-badge)
[![Tests](https://img.shields.io/github/actions/workflow/status/Anne-LaureS/LDAP-App-Role-Audit/tests.yml?branch=main&style=for-the-badge&label=Tests%205.1%20%C2%B7%207&logo=githubactions&logoColor=white)](https://github.com/Anne-LaureS/LDAP-App-Role-Audit/actions/workflows/tests.yml)
[![Licence MIT](https://img.shields.io/badge/Licence-MIT-0d1117?style=for-the-badge)](LICENSE)

Script PowerShell interrogeant un annuaire LDAP pour produire un export CSV
Application / Rôle / Description : utile pour un audit d'accès applicatifs (IAM/GRC) :
qui a accès à quoi, via quel rôle. Authentification et sélection des applications via
2 popups Windows Forms (`System.Windows.Forms`).

Validé de bout en bout contre un vrai Active Directory sur un lab Windows Server 2022 (voir
"Validation" plus bas) ; un serveur de démo public existe aussi si vous voulez juste l'essayer
sans annuaire à disposition.

Ce script produit la donnée source (qui a accès à quoi) ; la suite logique du pipeline
(détection des conflits de séparation des tâches (SoD), rôles inutilisés, campagnes de
recertification et révocations) est traitée dans
[IAM-Access-Recertification](https://github.com/Anne-LaureS/IAM-Access-Recertification), qui
consomme justement ce format CSV Application/Rôle/Membres.

Ce script audite en lecture seule les comptes/groupes déjà présents dans l'annuaire ; leur
création, mise à jour et désactivation (Joiner/Mover/Leaver) sont traitées côté écriture par
[IAM-JML-Lifecycle](https://github.com/Anne-LaureS/IAM-JML-Lifecycle) : le counterpart "provisioning"
de cet outil d'audit.

## 🗺️ En un coup d'œil

Le risque traité (en rouge), ce que fait le dépôt, ce qu'il apporte. Une couleur par dépôt, la même dans tout le portfolio.

```mermaid
%%{init: {"flowchart":{"wrappingWidth":220}}}%%
flowchart LR
  R["❓ Personne ne sait avec certitude<br/>qui a accès à quoi"]:::risk
  AD[("Active Directory<br/>un groupe = un rôle applicatif")]:::ad
  A["🔍 Audit en lecture seule<br/>LDAPS, applications choisies"]:::aud
  E["Export<br/>Application / Rôle / Membres"]:::aud
  Q["Qualité du catalogue de rôles<br/>familles, convention de nommage"]:::aud
  REC["🔁 IAM-Access-Recertification<br/>SoD, revues"]:::rec
  GOV["🧭 IAM-Governance-Roadmap<br/>taux de nommage conforme"]:::gov
  V["✅ Une donnée source fiable :<br/>chaque revue et chaque indicateur<br/>part de l'annuaire réel"]:::value
  R --> A
  AD --> A
  A --> E --> REC
  A --> Q --> GOV
  REC --> V
  GOV --> V
  classDef risk fill:#fee2e2,stroke:#dc2626,stroke-width:2px,color:#7f1d1d
  classDef value fill:#ffffff,stroke:#1f2328,stroke-width:2px,color:#1f2328
  classDef ad fill:#ffffff,stroke:#8c959f,stroke-dasharray:4 3,color:#1f2328
  classDef aud fill:#ccfbf1,stroke:#0d9488,stroke-width:2px,color:#1f2328
  classDef rec fill:#dcfce7,stroke:#16a34a,stroke-width:2px,color:#1f2328
  classDef jml fill:#fef9c3,stroke:#ca8a04,stroke-width:2px,color:#1f2328
  classDef pam fill:#ffedd5,stroke:#ea580c,stroke-width:2px,color:#1f2328
  classDef okta fill:#dbeafe,stroke:#2563eb,stroke-width:2px,color:#1f2328
  classDef bind fill:#fce7f3,stroke:#db2777,stroke-width:2px,color:#1f2328
  classDef k8s fill:#ede9fe,stroke:#7c3aed,stroke-width:2px,color:#1f2328
  classDef gov fill:#e2e8f0,stroke:#475569,stroke-width:2px,color:#1f2328
```

## 🗂️ Structure du repo

```text
LDAP-App-Role-Audit/
├── .github/                                 # CI GitHub Actions (tests 5.1 et 7) (1 fichier)
├── screenshots/                             # captures du lab (6 fichiers)
├── tests/                                   # tests Pester
│   ├── Quality.Tests.ps1                    # analyse statique de tous les scripts (PSScriptAnalyzer)
│   ├── Regression.Tests.ps1                 # résultats publiés rejoués sur l'audit du lab
│   └── Rules.Tests.ps1                      # familles de rôles et convention de nommage
├── .gitignore                               # fichiers exclus du dépôt
├── Audit_Applications_OU_ResolveNested.csv  # audit du lab : membres effectifs (groupes imbriqués résolus)
├── Audit_Applications_OU.csv                # audit du lab : membres directs des applications
├── Audit_Comptabilite.csv                   # audit d'une application (Comptabilité)
├── Audit_CRM.csv                            # audit d'une application (CRM)
├── Get-LdapAccountInventory.ps1             # inventaire des comptes désactivés
├── Get-LdapAppRoleAudit.ps1                 # script principal : audit application / rôle / membres
├── Get-RoleFamilyMapping.ps1                # rattache les rôles à leur famille
├── Invoke-LabAudit.ps1                      # lance l'audit du lab en une commande
├── LDAP_Applications_Roles_Audit.csv        # audit complet du lab (source des autres dépôts)
├── LDAP-App-Role-Audit-ForumSys.csv         # résultat de la démo sur le LDAP public ForumSys
├── LICENSE                                  # Licence MIT
├── Naming_Convention_Report.csv             # rapport de conformité du nommage des rôles
├── naming-convention.json                   # convention de nommage des rôles
├── PSScriptAnalyzerSettings.psd1            # réglages de l'analyse statique
├── README.md                                # ce document
├── Role_Family_Mapping.csv                  # rôles rattachés à leur famille
├── role-families.json                       # familles de rôles
├── Test-ForumsysDemo.ps1                    # démo sur le serveur LDAP public
├── Test-Lab.ps1                             # lance l'audit contre le lab Active Directory
└── Test-RoleNamingConvention.ps1            # contrôle la convention <Préfixe>-<Fonction>
```

## ⚙️ Ce que ça fait

1. **Popup 1** : identifiant (DN) + mot de passe → authentification LDAP (LDAPS par défaut)

   ![Popup d'authentification](screenshots/login-popup.png)

2. **Popup 2** : un ou plusieurs identifiants d'application à interroger (1 par ligne)
3. Recherche des groupes ("applications") correspondant à ces identifiants
4. Pour chaque application, recherche ses sous-groupes ("rôles")
5. Export CSV trié : nom de l'application, sa description, chacun de ses rôles avec sa
   description et son nombre de membres : une ligne `Role` vide = accès direct à l'application
   elle-même ; `Members` est extrait du DN de chaque membre (ex: `uid=curie,dc=...` → `curie`),
   pas de recherche LDAP supplémentaire par membre

Schéma utilisé par défaut : `groupOfUniqueNames`/`uniqueMember` (RFC 2256, standard OpenLDAP),
pas un schéma propriétaire : `-AppObjectClass`/`-RoleObjectClass`/`-MemberAttribute`/
`-AppNameAttribute` permettent d'adapter aux classes et attributs réels de votre annuaire (voir
Active Directory ci-dessous pour un exemple concret).

## ▶️ Utilisation

```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "votre-ldap.exemple.com" -BaseDN "ou=Applications,dc=exemple,dc=com"
```

Les 2 popups s'ouvrent ensuite pour l'authentification et la sélection des applications.

## 🧪 Validation : lab Active Directory (Windows Server 2022)

Scénario principal de test de ce script : un vrai contrôleur de domaine (VM Windows Server 2022,
`DC1`, domaine `society.local`, réseau isolé host-only/NAT, pas d'exposition externe). Le lab
initial comptait 8 applications et 21 utilisateurs de test, avec des comptes cumulant plusieurs
rôles/applications pour vérifier la détection des recoupements d'accès : le genre de
sur-privilège qu'un audit IAM doit faire remonter. Il a ensuite été **enrichi** (21 applications,
plus de 90 personnes, comptes admin/service/dormants, groupes imbriqués) : voir
[IAM-JML-Lifecycle](https://github.com/Anne-LaureS/IAM-JML-Lifecycle).

AD utilise un schéma différent de `groupOfUniqueNames` : les groupes de sécurité portent leurs
membres dans `member` (pas `uniqueMember`) et une OU n'a pas d'attribut `cn` (son nom est dans
`ou`). Deux façons de modéliser une "application", selon comment elle est structurée dans votre
AD :

**Application = un groupe, avec des membres directs (pas de rôle) :**
```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" `
    -AppObjectClass "group" -RoleObjectClass "group" -MemberAttribute "member"
```

**Application = une OU contenant des groupes-rôles** (un groupe ne peut pas avoir d'objets
enfants dans AD, seule une OU le peut : donc ce schéma s'impose dès qu'une application a des
sous-rôles à interroger) :
```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" `
    -AppObjectClass "organizationalUnit" -AppNameAttribute "ou" -RoleObjectClass "group" -MemberAttribute "member"
```

Les premiers tests réels ont été faits en LDAP non chiffré (`-Port 389 -UseTls:$false`), quand le DC n'avait pas
encore de certificat. Depuis, le DC a un certificat délivré par l'autorité du lab
([AD-LDAP-Bind-Debug-Lab](https://github.com/Anne-LaureS/AD-LDAP-Bind-Debug-Lab), scénario 7) : les audits du lab
(`Test-Lab.ps1`, `Invoke-LabAudit.ps1`, l'inventaire des comptes et le relevé mensuel d'IAM-Access-Recertification)
passent en **LDAPS, port 636**, la valeur par défaut du script. Le poste qui lance l'audit doit faire confiance à
l'autorité `society-DC1-CA`.

Vérifié le 21/12/2026 avec l'inventaire des comptes : connexion chiffrée au port 636, 108 comptes exportés (chemin du
fichier masqué).

![Inventaire des comptes en LDAPS : connecté à DC1.society.local:636, TLS actif, 108 comptes](screenshots/ldaps-inventaire-comptes.png)

Commande complète reprise dans [`Test-Lab.ps1`](Test-Lab.ps1) :
```powershell
.\Test-Lab.ps1
```

équivalent à :
```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" -AppObjectClass "organizationalUnit" -AppNameAttribute "ou" -RoleObjectClass "group" -MemberAttribute "member" -OutputCsv "LDAP_Applications_Roles_Audit.csv"
```

| Popup | Champ | Valeur |
|---|---|---|
| 1 : Login | Identifiant | `SOCIETY\Administrateur` |
| 2 : Applications | (une par ligne) | `CRM`, `ERP`, `SIRH`, `Comptabilite`, `RH`, `Juridique`, `Marketing`, `Support-N3` (lab initial), puis `CoreBanking`, `Credit`, `KYC-LCBFT`, `Paiements-SEPA`, `Tresorerie-Marches`, `Risques`, `Monetique`, `Achats`, `ITSM`, `SecOps`, `DevOps`, `Helpdesk` (lab enrichi), puis `IAM-Portail` (archétypes SoD), puis `HealthSide` (préparée pour la campagne de janvier 2027) |

### 📊 Résultats réels

Les 22 applications du lab (21 au 19/12/2026, puis HealthSide créée par anticipation le 20/12/2026 pour la campagne de janvier 2027) sont modélisées en OU avec groupes-rôles (la commande
`-AppObjectClass "group"` ci-dessus reste utile pour un AD où une application n'a pas de
sous-rôles, mais ce n'est plus le cas dans ce lab).

Voir détail : [`Audit_Applications_OU.csv`](Audit_Applications_OU.csv), 92 lignes (22 applications, export du 20/12/2026, après la clôture de la campagne 2 du 19/12 : les accès révoqués n'y figurent plus),
même commande que `Test-Lab.ps1` ci-dessus avec `-OutputCsv "Audit_Applications_OU.csv"`.

### 🔗 Accès indirects : `-ResolveNested`

Dans un annuaire d'entreprise, un accès passe souvent par un groupe imbriqué : la personne est dans
un profil (`G-ROLE-CREDIT-ADMIN`) et le profil est membre du rôle (`Credit-Admin`). Par défaut, le
script ne lit que les membres **directs** d'un rôle : le groupe apparaît alors sous son nom et la
personne derrière reste invisible pour tout outil d'analyse en aval.

Avec `-ResolveNested` (Active Directory uniquement), le script interroge le contrôleur de domaine
avec la règle de correspondance `LDAP_MATCHING_RULE_IN_CHAIN` et liste les **personnes** qui ont
réellement l'accès, en direct ou par imbrication :

```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" -AppObjectClass "organizationalUnit" -AppNameAttribute "ou" -RoleObjectClass "group" -MemberAttribute "member" -ResolveNested -OutputCsv "Audit_Applications_OU_ResolveNested.csv"
```

| Rôle | Sans `-ResolveNested` | Avec `-ResolveNested` |
|---|---|---|
| `Credit/Credit-Admin` | `G-ROLE-CREDIT-ADMIN` | `Sophie Nguyen (adm-snguyen)` |
| `CoreBanking/CoreBanking-Admin` | 4 membres, dont `G-ROLE-COREBANKING-ADMIN` | 5 membres : les personnes, dont `Cecile Durand`, ajoutée par erreur à ce profil |

Le commutateur est désactivé par défaut : sans lui, le comportement est strictement inchangé.
Résultat : [`Audit_Applications_OU_ResolveNested.csv`](Audit_Applications_OU_ResolveNested.csv), qui
alimente [IAM-Access-Recertification](https://github.com/Anne-LaureS/IAM-Access-Recertification).

Le script sert aussi à un audit ciblé sur une seule application (ex: un app owner qui veut
juste la revue de la sienne, pas tout l'annuaire) : même commande, `-OutputCsv` différent et un
seul nom saisi au popup 2 :

```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" -AppObjectClass "organizationalUnit" -AppNameAttribute "ou" -RoleObjectClass "group" -MemberAttribute "member" -OutputCsv "Audit_CRM.csv"
```
Popup applications : `CRM` → [`Audit_CRM.csv`](Audit_CRM.csv)

```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" -AppObjectClass "organizationalUnit" -AppNameAttribute "ou" -RoleObjectClass "group" -MemberAttribute "member" -OutputCsv "Audit_Comptabilite.csv"
```
Popup applications : `Comptabilite` → [`Audit_Comptabilite.csv`](Audit_Comptabilite.csv)

`lrousseau` cumule 3 rôles admin/lecture sur 2 applications distinctes (CRM + SIRH), `jdupont`
cumule Comptabilite-Admin et ERP-Utilisateur, `hlemoine` cumule Comptabilite-Standard et
ERP-Admin : exactement le type de recoupement qu'un audit d'accès applicatif doit détecter.

### 🤖 Mode non interactif : `-Credential` et `-AppIds`

Les deux popups ne sont pas adaptées à un audit répété ou planifié. Avec `-Credential` (identifiants
du bind) et `-AppIds` (liste des applications), le script n'affiche plus aucune fenêtre ; chaque
paramètre peut aussi être fourni seul pour ne supprimer que la popup correspondante :

```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "DC1.society.local" -BaseDN "OU=Applications,DC=society,DC=local" -AppObjectClass "organizationalUnit" -AppNameAttribute "ou" -RoleObjectClass "group" -MemberAttribute "member" -Credential (Get-Credential) -AppIds "CRM","Credit" -OutputCsv "Audit_exemple.csv"
```

[`Invoke-LabAudit.ps1`](Invoke-LabAudit.ps1) enchaîne ainsi les 4 audits du lab (toutes les applications en
membres directs, toutes les applications avec `-ResolveNested`, puis les audits ciblés CRM et Comptabilite)
en ne demandant les identifiants **qu'une seule fois** :

```powershell
.\Invoke-LabAudit.ps1
```

![Invoke-LabAudit.ps1 : les 4 audits enchaînés, identifiants saisis une seule fois](screenshots/invoke-lab-audit.png)

### 📇 Inventaire des comptes : `Get-LdapAccountInventory.ps1`

L'audit des rôles répond à « qui a accès à quoi ». Il ne dit rien sur les comptes eux-mêmes : un
compte inactif depuis des mois, sans propriétaire ou désactivé peut pourtant garder ses accès.
[`Get-LdapAccountInventory.ps1`](Get-LdapAccountInventory.ps1) exporte, en **lecture seule**, l'état
de tous les comptes utilisateur : activé/désactivé, dates de création, de dernière connexion et de
dernier changement de mot de passe, OU, description, département et nombre de groupes.

```powershell
.\Get-LdapAccountInventory.ps1
```

![Inventaire des comptes : 101 comptes exportés](screenshots/inventory-comptes.png)

Le résultat, `Accounts_Inventory.csv` (non publié : il contient des identifiants réels ; un exemple
anonymisé est dans [IAM-Access-Recertification](https://github.com/Anne-LaureS/IAM-Access-Recertification/blob/main/sample-data/Accounts_Inventory.csv)),
alimente la détection des comptes
dormants, orphelins et leavers encore actifs dans
[IAM-Access-Recertification](https://github.com/Anne-LaureS/IAM-Access-Recertification). Comme
`Get-LdapAppRoleAudit.ps1`, il n'utilise que du LDAP (pas de module ActiveDirectory), accepte
`-Credential` et la pagination le rend utilisable au-delà de 1000 comptes.

⚠️ `lastLogonTimestamp` est répliqué avec un décalage pouvant atteindre environ 14 jours : il ne
convient qu'à des seuils de plusieurs dizaines de jours (30, 60, 90). Il est vide pour un compte qui ne
s'est jamais connecté.

## 🗂️ Qualité du catalogue de rôles

L'audit dit qui détient quel rôle ; il ne dit pas **ce que représente** chaque rôle ni si son nom est
lisible par celui qui le recertifie. Deux scripts travaillent sur le CSV d'audit, sans accès à
l'annuaire (Windows PowerShell 5.1 ou PowerShell 7, sous Windows, Linux ou macOS).

### 🧬 Familles de rôles : `Get-RoleFamilyMapping.ps1`

Chaque rôle est rattaché à **une famille** RBAC et à un niveau de privilège, d'après les mots-clés de son
nom et de sa description ([`role-families.json`](role-families.json)). Le rattachement est une
proposition, à confirmer par le propriétaire de l'application ; un rôle sans famille est « Non classé »
et remonté pour qualification.

```powershell
.\Get-RoleFamilyMapping.ps1 -AuditCsv .\LDAP_Applications_Roles_Audit.csv
```

Sur le lab ([`Role_Family_Mapping.csv`](Role_Family_Mapping.csv)), les 70 rôles sont classés (au 20/12/2026, avec HealthSide ; la capture ci-dessous date de la photo à 67 rôles) :

![Rattachement des rôles du lab à une famille](screenshots/familles-de-roles.png)


| Famille | Niveau de privilège | Rôles | Exemples |
|---|---|---|---|
| Administration | Élevé | 21 | `CoreBanking-Admin`, `Security-Admin` |
| Exécution financière | Critique | 3 | `Paiements-Initiateur` (ordres de virement), `Tresorerie-FrontOffice`, `Tresorerie-BackOffice` |
| Approbation / validation | Élevé | 7 | `Paiements-Validateur`, `Credit-Decisionnaire`, `IAM-ApprobateurAcces`, `ITSM-ApprobateurChangement` |
| Attribution des accès | Élevé | 1 | `IAM-Provisioning` |
| Création de comptes | Élevé | 1 | `IAM-CreationComptes` |
| Modification de données de référence | Élevé | 1 | `ERP-ModificationTiers` (coordonnées bancaires des fournisseurs) |
| Déploiement / mise en production | Élevé | 1 | `ITSM-Deploiement` |
| Création / saisie | Standard | 6 | `Credit-Analyste` (instruction), `CoreBanking-Operateur`, `Achats-Manager` (engagement) |
| Contrôle / surveillance | Standard | 2 | `SecOps-Analyste` (alertes), `Risques-Analyste` (limites) |
| Pilotage métier | Standard | 2 | `CRM-Manager`, `Marketing-Owner` |
| Consultation | Faible | 12 | `CoreBanking-Consultation`, `CRM-Lecture` |
| Usage courant | Faible | 11 | `ERP-Utilisateur`, `Dev-Standard` |
| Test / technique | À qualifier | 1 | `PAM-Privileged-Test` |
| Non classé | À qualifier | 1 | `HealthSide-Gestionnaire` (fonction « Gestionnaire » absente du dictionnaire de familles) |

Ces familles sont celles qu'utilisent les archétypes SoD
d'[IAM-Access-Recertification](https://github.com/Anne-LaureS/IAM-Access-Recertification) : une règle
SoD oppose deux familles (par exemple Exécution financière et Approbation) au sein d'une application.
Les quatre familles Attribution des accès, Création de comptes, Modification de données de référence et
Déploiement ont été ajoutées avec l'application `IAM-Portail` et deux rôles `ERP` et `ITSM`, pour que
chaque archétype SoD ait un exemple réel dans le lab (création décrite dans
[IAM-JML-Lifecycle](https://github.com/Anne-LaureS/IAM-JML-Lifecycle)).

### 🔤 Convention de nommage : `Test-RoleNamingConvention.ps1`

Un rôle doit s'appeler `<Préfixe application>-<Fonction>`. Le préfixe est le nom de l'application ou
son code court déclaré dans le **dictionnaire de correspondance** ([`naming-convention.json`](naming-convention.json),
par exemple `KYC` pour `KYC-LCBFT`) ; la fonction appartient à une liste fermée (`Admin`, `Validateur`,
`Consultation`…). Le script signale aussi les rôles historiques (`Legacy`), les rôles de test et les
descriptions manquantes, propose un nom conforme et calcule le **taux de conformité**.

```powershell
.\Test-RoleNamingConvention.ps1 -AuditCsv .\LDAP_Applications_Roles_Audit.csv
```

Sur le lab ([`Naming_Convention_Report.csv`](Naming_Convention_Report.csv)) : **61 rôles conformes sur
70 (87,1 %)**. Les 6 rôles ajoutés pour les archétypes SoD respectent la convention (préfixe `IAM` déclaré
pour `IAM-Portail`) ; les 8 écarts précédents sont inchangés et `HealthSide-Gestionnaire` (fonction « Gestionnaire » non reconnue) s'y ajoute : à nommer ou à classer à la prochaine campagne.

Capture du 28/11/2026, à 67 rôles (59 conformes, 8 écarts) ; depuis, les 3 rôles de HealthSide portent le total à 70.

![Contrôle de la convention de nommage : écarts et noms suggérés](screenshots/convention-nommage.png)

| Rôle | Écart | Suggestion |
|---|---|---|
| `Dev-Admin`, `Dev-Standard` | préfixe `Dev` au lieu de `DevOps` | `DevOps-Admin`, `DevOps-Standard` |
| `IT-Admin`, `IT-Standard` | préfixe `IT` au lieu de `ITSM` | `ITSM-Admin`, `ITSM-Standard` |
| `Security-Admin` | préfixe `Security` au lieu de `SecOps` | `SecOps-Admin` |
| `Credit-Legacy-Admin`, `Monetique-Legacy-Operateur` | rôles historiques | fusionner dans `Credit-Admin`, `Monetique-Operateur` (existent déjà) |
| `PAM-Privileged-Test` | rôle de test rangé sous `Juridique`, sans description | à supprimer |

Les deux rôles historiques et le rôle de test sont aussi ceux que la détection des rôles alibis
d'IAM-Access-Recertification signale comme vides ou quasi-vides : un nom non conforme est souvent le
premier indice d'un rôle à nettoyer.

## 🌐 Démo rapide sur un LDAP public

Pas d'AD/LDAP sous la main ? Le script fonctionne aussi contre le serveur de démo public
[forumsys](https://www.forumsys.com/tutorials/integration-how-to/ldap/online-ldap-test-server/)
(lecture seule) :

```powershell
.\Test-ForumsysDemo.ps1
```

équivalent à :
```powershell
.\Get-LdapAppRoleAudit.ps1 -LdapServer "ldap.forumsys.com" -Port 389 -UseTls:$false -BaseDN "dc=example,dc=com" -OutputCsv "LDAP-App-Role-Audit-ForumSys.csv"
```

| Popup | Champ | Valeur |
|---|---|---|
| 1 : Login | Identifiant (DN) | `cn=read-only-admin,dc=example,dc=com` |
| 1 : Login | Mot de passe | `password` |
| 2 : Applications | (une par ligne) | `scientists`, `mathematicians`, `chemists` |

Export obtenu : [`LDAP-App-Role-Audit-ForumSys.csv`](LDAP-App-Role-Audit-ForumSys.csv).

## 🔐 Sécurité

- **LDAPS par défaut** (`-UseTls`, activé par défaut) : un bind simple non chiffré transmet
  l'identifiant et le mot de passe en clair sur le réseau, interceptable par quiconque peut
  observer le trafic. `-UseTls:$false` n'existe que pour tester contre le serveur de démo public
  ci-dessus (son certificat LDAPS est invalide) : ne jamais désactiver TLS contre un annuaire de
  production.
- **Mot de passe saisi via un champ masqué** (`UseSystemPasswordChar`), jamais en argument de
  ligne de commande en clair.

## ⚠️ Précautions si vous adaptez ce script

- **Listes d'attributs LDAP à retourner** : typer le tableau explicitement
  (`[string[]]$attrs = @("cn", "description")`) avant de l'utiliser comme paramètre `params
  string[]` d'un constructeur .NET (ex: `SearchRequest`). Un littéral `@(...)` passé
  directement en argument peut être silencieusement ignoré selon la plateforme : le filtre
  s'exécute sans erreur, mais aucun attribut n'est retourné.
- **Valeurs d'attributs multi-valeurs comme `uniqueMember`** : `System.DirectoryServices.Protocols`
  peut les renvoyer en `byte[]` plutôt qu'en texte selon le serveur/schéma. Si le paramètre
  d'une fonction est typé `[string[]]`, PowerShell convertit alors chaque `byte[]` en sa
  représentation décimale espacée (des chiffres) au lieu du texte attendu : sans erreur, juste
  un résultat silencieusement faux. Décoder explicitement en UTF-8 quand `$_ -is [byte[]]`
  (voir `Get-MemberNames` dans le script).

---

## ✅ Tests

Chaque push et chaque pull request lancent les tests ([`tests/`](tests/), Pester) sous **Windows PowerShell 5.1
et sous PowerShell 7** :

| Fichier | Ce qui est vérifié |
|---|---|
| [`Rules.Tests.ps1`](tests/Rules.Tests.ps1) | Sur un jeu expérimental : rattachement aux familles (mot-clé en début de mot, rôle de test prioritaire, CamelCase découpé, accents ignorés) ; convention de nommage (code court admis, mauvais préfixe avec nom attendu, rôle historique à fusionner, rôle de test, fonction hors liste, description absente, ordre du rapport) |
| [`Regression.Tests.ps1`](tests/Regression.Tests.ps1) | `Role_Family_Mapping.csv` et `Naming_Convention_Report.csv` rejoués à l'identique, octet pour octet, depuis l'audit publié du lab |
| [`Quality.Tests.ps1`](tests/Quality.Tests.ps1) | Analyse statique (PSScriptAnalyzer) de tous les scripts, zéro avertissement ; UTF-8 avec BOM |

Les tests ont trouvé un écart entre les deux versions : Windows PowerShell 5.1 et PowerShell 7 ne trient pas
« IT-Standard » et « ITSM-… » dans le même ordre (comparaison selon la culture, NLS contre ICU). Les rapports sont
maintenant triés de façon ordinale, sans casse : le même fichier sous les deux versions.

La connexion à l'annuaire et les fenêtres de saisie ne sont pas testées en CI : elles ont été validées contre
le lab Active Directory (section Validation).

## 📜 Licence

Publié sous licence [MIT](LICENSE) © 2026 Anne-LaureS : réutilisation libre, à condition de conserver la
mention de copyright. Fourni « tel quel », sans garantie.
