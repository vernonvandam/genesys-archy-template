<#
.SYNOPSIS
    Refreshes Archy's local schemas and cache, and tests the login.

.DESCRIPTION
    Runs "archy refresh" with the project's options file. Run it after setting up
    config\options.yaml, after upgrading Archy, or when a publish cannot find
    objects that you know exist in the org.

.EXAMPLE
    .\scripts\refresh-config.ps1

.EXAMPLE
    .\scripts\refresh-config.ps1 -OptionsFile config\options.uat.yaml
#>
[CmdletBinding()]
param(
    [string]$OptionsFile = "config\options.yaml"
)

# Work from the project root, wherever the script was started from.
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (-not (Test-Path $OptionsFile)) {
        Write-Error "Options file '$OptionsFile' not found. Copy config\options.template.yaml to config\options.yaml and fill it in."
        exit 2
    }

    archy refresh --optionsFile $OptionsFile

    if ($LASTEXITCODE -ne 0) {
        Write-Host "Refresh FAILED (exit code $LASTEXITCODE). Check the client ID, secret and location in $OptionsFile." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "Refresh complete." -ForegroundColor Green
}
finally {
    Pop-Location
}
