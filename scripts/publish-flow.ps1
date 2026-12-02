<#
.SYNOPSIS
    Saves or publishes a flow file to the org.

.DESCRIPTION
    Depending on the switches:
      -SaveOnly   "archy update": save and check in the existing flow WITHOUT
                  publishing (review it in Architect first).
      (default)   "archy publish": create or update the flow AND PUBLISH IT.
                  The new version goes live immediately.
    Before publishing, you are asked to type PUBLISH to confirm, unless -Force
    is used.

.EXAMPLE
    .\scripts\publish-flow.ps1 -File flows\Main_Call_Flow.yaml -SaveOnly

.EXAMPLE
    .\scripts\publish-flow.ps1 -File flows\Main_Call_Flow.yaml

.EXAMPLE
    # Publish to a different org with its own options file
    .\scripts\publish-flow.ps1 -File flows\Main_Call_Flow.yaml -OptionsFile config\options.uat.yaml
#>
[CmdletBinding(DefaultParameterSetName = "Publish")]
param(
    [Parameter(Mandatory)]
    [string]$File,

    [string]$OptionsFile = "config\options.yaml",

    [Parameter(ParameterSetName = "Save")]
    [switch]$SaveOnly,

    [Parameter(ParameterSetName = "Publish")]
    [switch]$Force
)

Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (-not (Test-Path $OptionsFile)) {
        Write-Error "Options file '$OptionsFile' not found. Copy config\options.template.yaml to config\options.yaml and fill it in."
        exit 2
    }
    if (-not (Test-Path $File)) {
        Write-Error "Flow file '$File' not found. Paths are relative to the project root, for example flows\Main_Call_Flow.yaml."
        exit 2
    }

    # Save without publishing
    if ($SaveOnly) {
        Write-Host "Saving $File (not publishing)..."
        archy update --file $File --optionsFile $OptionsFile

        if ($LASTEXITCODE -ne 0) {
            Write-Host "Save FAILED (exit code $LASTEXITCODE). If the flow does not exist yet, use 'archy create' instead." -ForegroundColor Red
            exit $LASTEXITCODE
        }
        Write-Host "Saved. The flow is NOT published - review and publish it in Architect." -ForegroundColor Green
        exit 0
    }

    # Publish (goes live)
    if (-not $Force) {
        Write-Host ""
        Write-Host "You are about to PUBLISH '$File' using '$OptionsFile'." -ForegroundColor Yellow
        Write-Host "The new version goes live immediately." -ForegroundColor Yellow
        $answer = Read-Host "Type PUBLISH to continue"
        if ($answer -cne "PUBLISH") {
            Write-Host "Cancelled. Nothing was published."
            exit 1
        }
    }

    Write-Host "Publishing $File..."
    archy publish --file $File --optionsFile $OptionsFile

    if ($LASTEXITCODE -ne 0) {
        Write-Host "Publish FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "Published. Re-export the flow so exports\ matches what is live." -ForegroundColor Green
}
finally {
    Pop-Location
}
