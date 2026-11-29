# Les résultats publiés sont rejoués à l'identique, octet pour octet, depuis l'audit publié de l'annuaire du
# lab (LDAP_Applications_Roles_Audit.csv) : sous Windows PowerShell 5.1 comme sous PowerShell 7.

BeforeAll {
    $script:Root = Split-Path $PSScriptRoot -Parent
    $script:Audit = Join-Path $Root 'LDAP_Applications_Roles_Audit.csv'
    $script:Out = Join-Path $TestDrive 'rejeu'
    New-Item -ItemType Directory $Out -Force | Out-Null
    Push-Location $Out
}

AfterAll { Pop-Location }

Describe 'Résultats publiés rejoués sur l''audit du lab' {
    It 'Get-RoleFamilyMapping reproduit Role_Family_Mapping.csv' {
        & (Join-Path $Root 'Get-RoleFamilyMapping.ps1') -AuditCsv $Audit -OutputCsv 'familles.csv' *> $null
        [IO.File]::ReadAllText((Join-Path $Out 'familles.csv')) | Should -BeExactly ([IO.File]::ReadAllText((Join-Path $Root 'Role_Family_Mapping.csv')))
    }

    It 'Test-RoleNamingConvention reproduit Naming_Convention_Report.csv' {
        & (Join-Path $Root 'Test-RoleNamingConvention.ps1') -AuditCsv $Audit -OutputCsv 'nommage.csv' *> $null
        [IO.File]::ReadAllText((Join-Path $Out 'nommage.csv')) | Should -BeExactly ([IO.File]::ReadAllText((Join-Path $Root 'Naming_Convention_Report.csv')))
    }
}
