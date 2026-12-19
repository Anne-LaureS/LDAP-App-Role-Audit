# Règles du catalogue de rôles, sur un jeu expérimental : rattachement aux familles (role-families.json) et
# convention de nommage (naming-convention.json). Aucun annuaire nécessaire.

BeforeAll {
    $script:Root = Split-Path $PSScriptRoot -Parent
    $D = Join-Path $TestDrive 'regles'
    New-Item -ItemType Directory $D -Force | Out-Null
    Push-Location $D
    $audit = @'
"Application","Role","RoleDescription","MemberCount"
"Achats","Achats-Admin","Rôle Administrateur Achats - accès complet","1"
"Achats","Achats-Lecture","Rôle Lecture Achats - consultation des commandes","2"
"Club","Club-Joueur","Membre du club de badminton","4"
"KYC-LCBFT","KYC-Analyste","Rôle Analyste KYC - instruction des alertes","2"
"DevOps","Dev-Admin","Rôle Administrateur DevOps","1"
"Credit","Credit-Admin","Rôle Administrateur Crédit","1"
"Credit","Credit-Legacy-Admin","Rôle historique Administrateur Crédit","1"
"CRM","CRM-Test","Rôle de test","1"
"CRM","CRM-Standard","","3"
"Tresorerie-Marches","Tresorerie-BackOffice","","1"
'@
    [IO.File]::WriteAllText((Join-Path $D 'audit.csv'), $audit, (New-Object Text.UTF8Encoding $true))
    & (Join-Path $Root 'Get-RoleFamilyMapping.ps1') -AuditCsv (Join-Path $D 'audit.csv') -OutputCsv 'familles.csv' *> $null
    & (Join-Path $Root 'Test-RoleNamingConvention.ps1') -AuditCsv (Join-Path $D 'audit.csv') -OutputCsv 'nommage.csv' *> $null
    $script:Fam = @{}; Import-Csv (Join-Path $D 'familles.csv') -Encoding UTF8 | ForEach-Object { $script:Fam[$_.Role] = $_ }
    $script:Nam = @{}; Import-Csv (Join-Path $D 'nommage.csv') -Encoding UTF8 | ForEach-Object { $script:Nam[$_.Role] = $_ }
}

AfterAll { Pop-Location }

Describe 'Rattachement des rôles aux familles' {
    It 'un rôle d''administration est rattaché à Administration (privilège Élevé)' {
        $Fam['Achats-Admin'].Family | Should -Be 'Administration'
        $Fam['Achats-Admin'].PrivilegeLevel | Should -Be 'Élevé'
        $Fam['Achats-Admin'].Status | Should -Be 'Proposé'
    }
    It 'un rôle de lecture est rattaché à Consultation (privilège Faible)' {
        $Fam['Achats-Lecture'].Family | Should -Be 'Consultation'
    }
    It 'un mot-clé doit commencer un mot : « badminton » ne fait pas un administrateur' {
        $Fam['Club-Joueur'].Family | Should -Be 'Non classé'
        $Fam['Club-Joueur'].Status | Should -Be 'À qualifier'
    }
    It 'un rôle de test passe avant toute autre famille' {
        $Fam['CRM-Test'].Family | Should -Be 'Test / technique'
    }
    It 'le CamelCase est découpé : BackOffice trouve « back office » (Exécution financière)' {
        $Fam['Tresorerie-BackOffice'].Family | Should -Be 'Exécution financière'
        $Fam['Tresorerie-BackOffice'].MatchedKeyword | Should -Be 'back office'
    }
    It 'les accents sont ignorés : « Crédit » est lu comme « credit »' {
        $Fam['Credit-Admin'].Family | Should -Be 'Administration'
    }
}

Describe 'Convention de nommage <Préfixe>-<Fonction>' {
    It 'un nom conforme n''a aucun constat' {
        $Nam['Achats-Admin'].Compliant | Should -Be 'Oui'
        $Nam['Achats-Admin'].Issues | Should -BeNullOrEmpty
    }
    It 'le code court du dictionnaire est un préfixe admis (KYC pour KYC-LCBFT)' {
        $Nam['KYC-Analyste'].Compliant | Should -Be 'Oui'
    }
    It 'un mauvais préfixe est signalé avec le nom attendu' {
        $Nam['Dev-Admin'].Compliant | Should -Be 'Non'
        $Nam['Dev-Admin'].Issues | Should -Match 'Préfixe'
        $Nam['Dev-Admin'].SuggestedName | Should -Be 'DevOps-Admin'
    }
    It 'un rôle historique dont le nom cible existe déjà est à fusionner' {
        $Nam['Credit-Legacy-Admin'].Issues | Should -Match 'Legacy'
        $Nam['Credit-Legacy-Admin'].SuggestedName | Should -Be 'Fusionner dans Credit-Admin (existe déjà)'
    }
    It 'un rôle de test est à supprimer, sans nom suggéré' {
        $Nam['CRM-Test'].Issues | Should -Match 'Rôle de test'
        $Nam['CRM-Test'].SuggestedName | Should -BeNullOrEmpty
    }
    It 'une fonction hors liste est signalée' {
        $Nam['Club-Joueur'].Issues | Should -Match 'Fonction « Joueur » non reconnue'
    }
    It 'une description métier absente est signalée' {
        $Nam['CRM-Standard'].Issues | Should -Match 'Description métier absente'
    }
    It 'les rôles non conformes viennent en premier, triés sans tenir compte de la casse' {
        $rows = @(Import-Csv 'nommage.csv' -Encoding UTF8)
        $rows[0].Compliant | Should -Be 'Non'
        @($rows | Where-Object Compliant -eq 'Oui')[0].Role | Should -Be 'Achats-Admin'
    }
}
