#Requires -Version 5.1
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('install', 'uninstall')]
    [string]$Action,

    [Parameter(Mandatory = $true)]
    [string]$Program
)

$ErrorActionPreference = 'Continue'

$rules = @(
    @{ Name = 'LabKOT Counter HTTP'; Protocol = 'TCP'; Port = 8765; Dir = 'in' },
    @{ Name = 'LabKOT Counter Discovery'; Protocol = 'UDP'; Port = 8766; Dir = 'in' },
    @{ Name = 'LabKOT Counter Discovery Out'; Protocol = 'UDP'; Port = 8766; Dir = 'out' }
)

function Remove-LabKotRule([string]$Name) {
    netsh advfirewall firewall delete rule name="$Name" | Out-Null
}

if ($Action -eq 'uninstall') {
    foreach ($rule in $rules) {
        Remove-LabKotRule -Name $rule.Name
    }
    exit 0
}

if (-not (Test-Path -LiteralPath $Program)) {
    Write-Error "Counter executable not found: $Program"
    exit 1
}

foreach ($rule in $rules) {
    Remove-LabKotRule -Name $rule.Name
    netsh advfirewall firewall add rule `
        name="$($rule.Name)" `
        dir="$($rule.Dir)" `
        action=allow `
        protocol="$($rule.Protocol)" `
        localport="$($rule.Port)" `
        profile=private `
        program="$Program" | Out-Null
}

exit 0
