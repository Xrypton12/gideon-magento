# Run once elevated: adds magento.test for local Magento Docker (compose.magento-2.4.8-p4.yaml).
$hostsPath = "$env:WINDIR\System32\drivers\etc\hosts"
$line = "127.0.0.1 magento.test"
$raw = Get-Content -Path $hostsPath -Raw
if ($raw -match '(?m)^\s*127\.0\.0\.1\s+magento\.test\b') {
    Write-Host "Already present: $line"
    exit 0
}
Add-Content -Path $hostsPath -Value "`n$line" -Encoding ascii
Write-Host "Added: $line"
