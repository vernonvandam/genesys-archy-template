<#
.SYNOPSIS
    Exports a single Architect flow to exports\<flowType>\.

.EXAMPLE
    .\scripts\export-flow.ps1 -Name "Main_Call_Flow" -Type inboundcall

.EXAMPLE
    # Export a specific (older) version, for example to roll back
    .\scripts\export-flow.ps1 -Name "Main_Call_Flow" -Type inboundcall -Version 41
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Name,

    [Parameter(Mandatory)]
    [ValidateSet("inboundcall", "inqueuecall", "outboundcall", "securecall",
                 "inboundchat", "inboundemail", "inboundshortmessage",
                 "inqueueshortmessage", "inqueueemail", "commonmodule", "bot",
                 "digitalbot", "voicemail", "voicesurvey", "workflow",
                 "workitem", "surveyinvite", "emailsend")]
    [string]$Type,

    [string]$Version = "latest",

    [string]$OptionsFile = "config\options.yaml",

    [string]$OutputRoot = "exports"
)

Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (-not (Test-Path $OptionsFile)) {
        Write-Error "Options file '$OptionsFile' not found. Copy config\options.template.yaml to config\options.yaml and fill it in."
        exit 2
    }

    # ValidateSet is case-insensitive, Archy is not.
    $Type = $Type.ToLower()

    $outputDir = Join-Path $OutputRoot $Type
    if (-not (Test-Path $outputDir)) {
        New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
    }

    Write-Host "Exporting '$Name' ($Type, version $Version)..."

    archy export `
        --flowName "$Name" `
        --flowType $Type `
        --flowVersion $Version `
        --optionsFile $OptionsFile `
        --exportType yaml `
        --outputDir $outputDir `
        --force

    if ($LASTEXITCODE -ne 0) {
        Write-Host "Export FAILED (exit code $LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host "Exported to $outputDir" -ForegroundColor Green
}
finally {
    Pop-Location
}
