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