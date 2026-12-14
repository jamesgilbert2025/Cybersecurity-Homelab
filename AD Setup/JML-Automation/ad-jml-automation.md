# Active Directory Identity Lifecycle Automation (Joiner, Mover, Leaver)

**Status:** Joiner complete. Mover and Leaver planned.

## Executive Objective

Creating accounts by hand is slow and easy to get wrong: a typo in a username or a user placed in the wrong OU can cause access problems later. This project uses PowerShell to provision Active Directory users from a CSV file, so every account is created the same way and lands in the right place.

It is the first stage of a Joiner, Mover, Leaver (JML) workflow, a core process in Identity and Access Management.

## Architecture Topology

| Component | Detail |
|---|---|
| Hypervisor | Proxmox VE |
| Domain controller | Windows Server 2022 VM |
| Domain | `khoo.local` |
| Tooling | PowerShell, Active Directory module |

```
khoo.local
└── Staff (OU)
    ├── Busser
    ├── Driver
    ├── Front
    ├── Manager
    ├── Packer
    └── Server
```

## Operational Execution

### 1. Input data

`users.csv`, stored next to the script. The `Department` value must match an OU name.

```csv
First,Last,Username,Department
Test,Server,tserver,Server
Test,Driver,tdriver,Driver
```

I confirmed it parsed correctly before touching AD:

```powershell
Import-Csv .\users.csv | Format-Table
```

### 2. Provisioning script

`New-Users.ps1`

```powershell
$pw = Read-Host "Temp password" -AsSecureString
Import-Csv .\users.csv | ForEach-Object {
    if (Get-ADUser -Filter "SamAccountName -eq '$($_.Username)'") {
        Write-Host "Skipping $($_.Username), already exists"
        return
    }
    New-ADUser -Name "$($_.First) $($_.Last)" -GivenName $_.First -Surname $_.Last `
        -SamAccountName $_.Username -UserPrincipalName "$($_.Username)@khoo.local" `
        -Path "OU=$($_.Department),OU=Staff,DC=khoo,DC=local" `
        -AccountPassword $pw -ChangePasswordAtLogon $true -Enabled $true
}
```

Design choices:

- **No hardcoded password.** It is entered at runtime as a secure string.
- **Forced password change** at first logon.
- **OU placement driven by data**, using the `Department` column.
- **Safe to rerun.** Existing usernames are skipped.

### 3. Dry run

My first version had `-WhatIf` on `New-ADUser`, which showed where each account would be created without changing anything.

![Dry run with -WhatIf](images/01-whatif-dry-run.png)

### 4. Verification

After removing `-WhatIf` and running the script:

```powershell
Get-ADUser -Filter * -SearchBase "OU=Staff,DC=khoo,DC=local" | Format-Table Name, SamAccountName, Enabled
```

Both test accounts were created and enabled. Other account names are redacted.

![Verifying the new users](images/02-verify-users.png)

### 5. Duplicate handling

I then added the existence check and ran the script again. Both users were skipped with no errors.

![Rerun skipping existing users](images/03-duplicate-check.png)

## Troubleshooting

| Problem | Cause | Fix |
|---|---|---|
| `Import-Csv` could not find `users.csv` | Notepad saved it as `users.csv.txt` | Checked with `ls`, then used `Rename-Item` |
| `Get-ADUser` parameter not found | Typed `-SerachBase` | Corrected to `-SearchBase` |

## Log Analysis

Planned: confirm that account creation (Windows Event ID 4720) appears in Wazuh, giving an audit trail for provisioning.

## Hardening and Remediation

Current limitations and how I plan to address them:

- All users in a batch share one temporary password. Next: generate a unique one per user.
- The script runs as the domain Administrator. Next: use a delegated account with least privilege.
- There is no input validation or log file. Next: check for missing fields and invalid OUs, and record each result.

## Roadmap

- [x] **Joiner:** create users from CSV in department OUs
- [ ] **Role-based access:** add users to department security groups
- [ ] **Mover:** update OU and groups when someone changes roles
- [ ] **Leaver:** disable the account, remove groups, move to a Disabled OU
