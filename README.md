# Genesys Cloud Architect flows (Archy)

This folder holds the tooling we use to **export** and **import/publish** a customer's Genesys Cloud Architect flows from the command line with **Archy**, Genesys's official YAML flow tool.

Every engineer uses the same layout, scripts and commands. Only the credentials differ.

> **Read [Important warnings](#important-warnings) before you run anything.** Running Archy with `--debug` writes the OAuth client secret into the log files, and `publish` puts a flow live immediately.

---

## Contents

1. [How it works](#how-it-works)
2. [Folder structure](#folder-structure)
3. [Set up Archy (one time per machine)](#set-up-archy-one-time-per-machine)
4. [Configure this project](#configure-this-project)
5. [Everyday use](#everyday-use)
6. [Changing and publishing a flow](#changing-and-publishing-a-flow)
7. [Moving flows between orgs (substitutions)](#moving-flows-between-orgs-substitutions)
8. [Troubleshooting](#troubleshooting)
9. [Important warnings](#important-warnings)
10. [Rules of the road](#rules-of-the-road)

---

## How it works

```
 Genesys Cloud org (mypurecloud.com.au / ap-southeast-2)
        │                                   ▲
        │  archy export                     │  archy publish / create / update
        ▼                                   │
  exports/<flowType>/<Flow Name>_vN-0.yaml  │
        │                                   │
        │  copy + edit                      │
        ▼                                   │
  flows/<Flow Name>.yaml  ─────────────────┘
```

- Archy logs in to the customer's org with an **OAuth client (client credentials grant)**. The credentials are in `config/options.yaml`.
- `archy export` pulls a flow out of Architect as a readable YAML file.
- `archy publish` creates the flow if it is missing, or updates it if it exists, **and publishes it. The new version goes live immediately.**
- Archy keeps its working data (schemas, cache, logs) in `archy-home/`. Its location is set by `homeDir` in the options file.

There is **one org** in `config/options.yaml`. Every flow, whatever its name prefix, lives in that same org. Prefixes such as `Test_` or `zBackup_` are naming conventions, not separate environments. **Every publish goes to production.**

---

## Folder structure

| Path | What it is | In git? |
|---|---|---|
| `config/options.template.yaml` | Template for the options file. Copy it to create your own. | ✅ |
| `config/options.yaml` | **Your** credentials and org settings. Never share or commit it. | ❌ (gitignored) |
| `config/flows.template.csv` | Sample flow list for `export-all.ps1`. Copy it to create your own. | ✅ |
| `config/flows.csv` | The customer's list of flows to export. Customer data, so it stays local. | ❌ (gitignored) |
| `scripts/refresh-config.ps1` | Runs `archy refresh`. Use it to test the login and update Archy's local cache. | ✅ |
| `scripts/export-flow.ps1` | Exports one flow (latest or a specific version). | ✅ |
| `scripts/export-all.ps1` | Exports every flow in `config/flows.csv` and reports any that failed. | ✅ |
| `scripts/publish-flow.ps1` | Saves a flow file without publishing, or publishes it after you confirm. | ✅ |
| `exports/<flowType>/` | Raw exports, one subfolder per flow type (`inboundcall`, `inqueuecall`, `bot`, `commonmodule`, …). Treat it as read-only. | ❌ (gitignored) |
| `flows/` | Working copies of flows you are changing. The source for `publish`. Customer data. | ❌ (gitignored, except `.keep`) |
| `archy-home/` | Archy's working folder: `schemas/` and `debug/` logs. Archy creates it. | ❌ (gitignored) |

All scripts work out the project root themselves, so you can run them from any folder. Run `Get-Help .\scripts\<name>.ps1 -Detailed` to see every parameter and example.

Export file names follow this pattern: `<Flow Name>_v<version>-0.yaml`. For example, `Main_Call_Flow_v425-0.yaml` is version 425 of `Main_Call_Flow`.

---

## Set up Archy (one time per machine)

### 1. Install Archy

1. Download the **Windows** build from the Genesys Developer Center: <https://developer.genesys.cloud/devapps/archy/install>
2. Extract it to a permanent folder, for example `C:\gcti\archy\`.
3. Add that folder to your **PATH**: *System Properties → Environment Variables → User variables → Path → New*.
4. Open a **new** PowerShell window and check:
   ```powershell
   archy version
   archy checkVersion   # tells you if a newer Archy is available
   ```
   This project was last run with **Archy 2.43.1**. Keep the whole team on roughly the same version.

### 2. Let PowerShell run the scripts

The `.ps1` scripts are unsigned, so you need to allow local scripts once:

```powershell
Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
```

If you'd rather not change the policy, run a script with `powershell -ExecutionPolicy Bypass -File scripts\export-all.ps1`.

### 3. Get an OAuth client

Archy needs a Genesys Cloud OAuth client with these settings:

- **Grant type:** Client Credentials
- **Token duration:** 86400 seconds (Genesys's recommendation)
- **Roles:** a role with the Architect permissions you need. Read-only access is enough for export. Publishing needs Architect flow add, edit and publish permissions. See [Architect permissions overview](https://help.mypurecloud.com/articles/architect-permissions-overview/).

Ask the customer's org admin for a client ID and secret. **Don't reuse an OAuth client created for something else** (see Important warnings).

> You do **not** need `archy setup`. That command saves credentials globally on your machine. This project passes them per customer with `--optionsFile` instead, which keeps customers separate.

---

## Configure this project

1. Copy the template:
   ```powershell
   cd C:\gcti\Archy-Clients\<client_folder>
   Copy-Item config\options.template.yaml config\options.yaml
   ```
2. Edit `config/options.yaml`:
   ```yaml
   homeDir: "C:\\gcti\\Archy-Clients\\<client_folder>\\archy-home"   # double backslashes are required
   location: mypurecloud.com.au                           # org region (this one is Sydney)
   clientId: <your client id>
   clientSecret: <your client secret>
   ```
   If your copy of the project is somewhere other than `C:\gcti\Archy-Clients\<client_folder>`, change `homeDir` to match.
3. Create the flow list for `export-all.ps1`:
   ```powershell
   Copy-Item config\flows.template.csv config\flows.csv
   ```
   Replace the sample rows with the customer's flows, one `Name,Type` row per flow. Put names in quotes if they contain commas or leading or trailing spaces.
4. Test the connection:
   ```powershell
   .\scripts\refresh-config.ps1
   ```
   It should end with `Refresh complete.`

---

## Everyday use

> Raw `archy` commands use relative paths such as `config\options.yaml`, so run them from the project root (`C:\gcti\Archy-Clients\<client_folder>`). The scripts handle this themselves.

### Export a single flow

```powershell
.\scripts\export-flow.ps1 -Name "Main_Call_Flow" -Type inboundcall

# A specific older version, for example to roll back
.\scripts\export-flow.ps1 -Name "Main_Call_Flow" -Type inboundcall -Version 41
```

- `-Name` must match the name in Architect. Archy matches it without regard to case.
- `-Type` must be one of: `inboundcall`, `inqueuecall`, `outboundcall`, `securecall`, `inboundchat`, `inboundemail`, `inboundshortmessage`, `inqueueshortmessage`, `inqueueemail`, `commonmodule`, `bot`, `digitalbot`, `voicemail`, `voicesurvey`, `workflow`, `workitem`, `surveyinvite`, `emailsend`. Press Tab after `-Type` to cycle through them.
- The file goes to `exports\<type>\` and overwrites an existing file with the same name.

### Export everything

```powershell
.\scripts\export-all.ps1
```

The script exports every flow listed in `config\flows.csv` to `exports\<flowType>\`. A large org (about 250 flows) takes around 30 minutes.

When it finishes, it prints `Export complete: X of Y succeeded`. If any flow failed, it lists those flows, saves them to `exports\export-failures.csv` and exits with code 1. **Read that list every time.** A failed flow is not in the backup. A clean run deletes any old `export-failures.csv`. Rows with an invalid flow type are skipped and reported as failures too.

If you add a new flow in Architect, **add it to `config\flows.csv`** or it won't be backed up.

### Refresh Archy's cache

```powershell
.\scripts\refresh-config.ps1
```

Run this after Archy upgrades, or after big org changes such as new queues or data actions if a publish reports objects it can't find.

### Other useful commands

| Command | What it does |
|---|---|
| `archy create --file <f> --optionsFile …` | Creates a new flow and saves it **without publishing**. Fails if the flow already exists. |
| `archy update --file <f> --optionsFile …` | Updates an existing flow and saves it **without publishing**. |
| `archy publish --file <f> --optionsFile …` | Creates or updates the flow **and publishes it (live)**. |
| `archy doesFlowExist --flowName … --flowType … --optionsFile …` | Checks whether a flow exists. |
| `archy versionList --flowName … --flowType … --optionsFile …` | Lists the flow's versions. |
| `archy help <command>` | Shows the full options for any command. |

---

## Changing and publishing a flow

1. **Export the current live version** so you start from the latest state, not a stale file:
   ```powershell
   .\scripts\export-flow.ps1 -Name "Main_Call_Flow" -Type inboundcall
   ```
2. **Copy it into `flows/` without the version suffix:**
   ```powershell
   Copy-Item "exports\inboundcall\Main_Call_Flow_v46-0.yaml" "flows\Main_Call_Flow.yaml"
   ```
3. **Edit** `flows\Main_Call_Flow.yaml`. Archy ships JSON schemas in `archy-home\schemas\`. Point VS Code's YAML extension at `ArchyFlow.schema.json` to get autocomplete and error checking.
4. **Save without publishing** if you want to review it in the Architect UI first:
   ```powershell
   .\scripts\publish-flow.ps1 -File flows\Main_Call_Flow.yaml -SaveOnly
   ```
   This uses `archy update`, so the flow must already exist. For a brand-new flow, use `archy create` instead.
5. **Publish** inside an agreed change window:
   ```powershell
   .\scripts\publish-flow.ps1 -File flows\Main_Call_Flow.yaml
   ```
   The script asks you to type `PUBLISH` to confirm. `-Force` skips the prompt, for scheduled or scripted use only.
6. **Re-export** so `exports/` holds the newly published version.

**Rollback:** export the previous version with `export-flow.ps1 -Version <n>`, then publish that file. Note it in the change record.

**Locks:** if someone has the flow checked out in the Architect UI, the publish fails. Ask them to check it in. Don't force your way past it.

---

## Moving flows between orgs (substitutions)

Exported YAML refers to queues, prompts, schedules, data actions and other objects **by name**. Importing into a different org fails unless objects with those exact names exist there.

To make one file work in several orgs, replace org-specific values in the YAML with placeholders:

```yaml
transferToAcd:
  targetQueue:
    lit:
      name: "{{queueName}}"
```

Then define the values in each org's options file:

```yaml
substitutions:
  queueName: Support Queue
```

Archy replaces the placeholders before it saves or publishes. Keep a separate options file for each target org, for example `config/options.uat.yaml`, and pass the one you need with `--optionsFile`.

---

## Troubleshooting

| Symptom | Likely cause / fix |
|---|---|
| `unable to authenticate with the supplied client ID and secret` | Wrong ID or secret, the client isn't a **Client Credentials** grant, `location` is wrong (check the org's region, for example `mypurecloud.com.au`), or the secret has been rotated. |
| `archy` is not recognised | Archy's folder isn't on PATH, or you haven't opened a new terminal since adding it. |
| `…cannot be loaded because running scripts is disabled` | See *Let PowerShell run the scripts* above. |
| `Options file 'config\options.yaml' not found` | You haven't created it yet. Copy `config\options.template.yaml` to `config\options.yaml`. When running raw `archy` commands, also make sure you're in the project root. |
| `Flow list 'config\flows.csv' not found` | Copy `config\flows.template.csv` to `config\flows.csv` and list the customer's flows. |
| Publish or save says a queue, prompt or data action can't be found | The object was renamed or deleted, or doesn't exist in this org. Run `refresh-config.ps1`. For cross-org work, use substitutions. |
| Export reports that the flow isn't found | The name or type in `config\flows.csv` is wrong, or the flow was deleted or renamed in Architect. |
| You need more detail | Re-run the single failing command with `--debug` and read the newest file in `archy-home\debug\`. **Delete that log afterwards** (it contains the client secret). |

---

## Important warnings

1. **`--debug` writes the OAuth client secret in plain text into the log file.**
   Every run with `--debug` writes a file to `archy-home\debug\` that contains the client ID **and secret**. The scripts don't use `--debug`.
   - Only use `--debug` to troubleshoot a single command, then delete the log.
   - Delete `archy-home\debug\*` before you zip or copy a customer folder for anyone.
   - If a folder has ever been shared with logs in it, **rotate the client secret**.

2. **`publish` means live.** Most customers have one org per options file, so there is no test stage between publishing and production. Use `-SaveOnly` first to review the flow in Architect, and publish inside an agreed change window.

3. **Use a dedicated OAuth client for Archy.** Don't reuse a client created for another integration. Its roles were set up for something else, and with one shared secret every publish looks like the same identity, so there's no record of who changed what. Ideally create one client per engineer, with only the Architect permissions needed.

4. **Keep `config/flows.csv` up to date.** New flows aren't exported until someone adds them. Deleted or renamed flows show up in the end-of-run failure list. Flow *types* must be lowercase.

5. **Version history needs a different export naming.** Export file names include the version number, so re-exporting creates a *new* file instead of changing the old one, and git can't compare them. If you want history for a customer, keep it in a private customer repo and export with `--exportFileName "<Flow Name>.yaml"` (no version). Never commit customer flows to this template repo.

---

## Rules of the road

- Never commit, email, Teams-message or zip `config/options.yaml` or `archy-home/debug/`.
- Always export before you edit. Never edit a file in `exports/` directly.
- Save with `-SaveOnly` and review in Architect before you publish anything significant.
- `publish` means production. Agree the change window first and log the flow name and version in the change record.
- Keep `config/flows.csv` up to date when flows are added, renamed or deleted.
- This repo is the template only. No customer flows, flow lists or credentials go in it.
