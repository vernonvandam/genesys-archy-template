<#
.SYNOPSIS
    Exports every flow listed in config\flows.csv to exports\<flowType>\.

.DESCRIPTION
    The flow list is kept in config\flows.csv, not in this script, so customer
    flow names never end up in git (config\flows.csv is gitignored).
    Start from config\flows.template.csv.

    CSV columns:  Name,Type
      - Name must match the flow name in Architect. Quote it if it contains
        commas or leading/trailing spaces.
      - Type must be a lowercase Archy flow type, for example inboundcall.
      - Rows whose Name starts with # are skipped.

    At the end the script prints a summary. If any flow failed, it lists them,
    saves them to exports\export-failures.csv and exits with code 1.

.EXAMPLE
    .\scripts\export-all.ps1

.EXAMPLE
    .\scripts\export-all.ps1 -FlowList config\flows.uat.csv -OptionsFile config\options.uat.yaml
#>
[CmdletBinding()]
param(
    [string]$FlowList    = "config\flows.csv",
    [string]$OptionsFile = "config\options.yaml",
    [string]$OutputRoot  = "exports"
)

$validTypes = @(
    "inboundcall", "inqueuecall", "outboundcall", "securecall",
    "inboundchat", "inboundemail", "inboundshortmessage",
    "inqueueshortmessage", "inqueueemail", "commonmodule", "bot",
    "digitalbot", "voicemail", "voicesurvey", "workflow",
    "workitem", "surveyinvite", "emailsend"
)

Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (-not (Test-Path $OptionsFile)) {
        Write-Error "Options file '$OptionsFile' not found. Copy config\options.template.yaml to config\options.yaml and fill it in."
        exit 2
    }
    if (-not (Test-Path $FlowList)) {
        Write-Error "Flow list '$FlowList' not found. Copy config\flows.template.csv to config\flows.csv and list the flows to export."
        exit 2
    }

    $flows = @(Import-Csv -Path $FlowList | Where-Object { $_.Name -and -not $_.Name.StartsWith("#") })
    if ($flows.Count -eq 0) {
        Write-Error "No flows found in '$FlowList'."
        exit 2
    }

    $failureFile = Join-Path $OutputRoot "export-failures.csv"
    $failed = @()
    $total  = $flows.Count
    $i      = 0

    foreach ($flow in $flows) {
        $i++
        $type = "$($flow.Type)".Trim().ToLower()

        if ($validTypes -notcontains $type) {
            Write-Host "[$i/$total] SKIPPED '$($flow.Name)': '$($flow.Type)' is not a valid flow type." -ForegroundColor Red
            $failed += [pscustomobject]@{ Name = $flow.Name; Type = $flow.Type; ExitCode = "invalid type" }
            continue
        }

        $outputDir = Join-Path $OutputRoot $type
        if (-not (Test-Path $outputDir)) {
            New-Item -ItemType Directory -Path $outputDir -Force | Out-Null
        }

        Write-Host "[$i/$total] Exporting $($flow.Name) ($type)..."

        archy export `
            --flowName "$($flow.Name)" `
            --flowType $type `
            --optionsFile $OptionsFile `
            --exportType yaml `
            --outputDir $outputDir `
            --force

        if ($LASTEXITCODE -ne 0) {
            Write-Host "  FAILED (exit code $LASTEXITCODE)" -ForegroundColor Red
            $failed += [pscustomobject]@{ Name = $flow.Name; Type = $type; ExitCode = $LASTEXITCODE }
        }
    }

    Write-Host ""
    Write-Host "Export complete: $($total - $failed.Count) of $total succeeded."

    if ($failed.Count -gt 0) {
        Write-Host "$($failed.Count) flow(s) failed:" -ForegroundColor Red
        $failed | Format-Table -AutoSize | Out-String | Write-Host
        $failed | Export-Csv -Path $failureFile -NoTypeInformation
        Write-Host "Failure list saved to $failureFile"
        exit 1
    }
    elseif (Test-Path $failureFile) {
        Remove-Item $failureFile
    }
}
finally {
    Pop-Location
}
