#Requires -RunAsAdministrator
<#
.SYNOPSIS
  Append magento.test (and optional extra names) to the Windows hosts file.
.EXAMPLE
  .\scripts\add-magento-hosts.ps1
  .\scripts\add-magento-hosts.ps1 -HostNames @('magento.test','foo.test')
#>
param(
  [string[]] $HostNames = @('magento.test')
)

$hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"
$content = Get-Content -LiteralPath $hostsPath -Raw -ErrorAction Stop

foreach ($name in $HostNames) {
  if ($content -match [regex]::Escape($name)) {
    Write-Host "Already present: $name"
    continue
  }
  $line = "127.0.0.1`t$name"
  Add-Content -LiteralPath $hostsPath -Value "`r`n$line" -Encoding ascii
  Write-Host "Added: $line"
}

Write-Host "Done. Path: $hostsPath"
