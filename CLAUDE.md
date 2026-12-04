# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A single PowerShell script, `Get-LogSummary.ps1`, that summarizes Windows event logs into one self-contained HTML report. `Run.cmd` is the double-click launcher; it takes an optional number of days and language (`en` or `bg`).

## Commands

```powershell
.\Run.cmd 7 bg                               # last 7 days, Bulgarian, opens the report
powershell -NoProfile -ExecutionPolicy Bypass -File .\Get-LogSummary.ps1 -Days 1 -NoOpen
.\Get-LogSummary.ps1 -LogName System -OutDir <dir> -NoOpen
```

There is no build step, linter config or test suite. To verify a change, run the script with `-NoOpen` under Windows PowerShell 5.1 (`powershell`, which `Run.cmd` uses, not only `pwsh`) and check the generated HTML. The Security log is read only in an elevated session, so that branch is not exercised otherwise.

## Constraints

- **Read-only:** the script must never change the system. The only thing it writes is the report in `OutDir` (default `reports\`, which holds generated output, not source).
- **Windows PowerShell 5.1 compatibility:** for example, `$PSScriptRoot` is empty inside `param()`, so the `OutDir` default is set in the body.
- **Encoding:** keep `Get-LogSummary.ps1` as UTF-8 **with BOM**. Without it, 5.1 misreads the Bulgarian strings.
- **Languages:** English is the default, Bulgarian is optional (`-Language`, and the EN/BG switch in the report). Every user-facing string is an English/Bulgarian pair; in HTML use `Bi`, and JS-set strings live in the `text` object. Code comments are in English.
- **Untrusted content:** event log text goes into HTML only through `Enc` (HtmlEncode). The report's CSP is `default-src 'none'`, so CSS and JS stay inline with no external resources.

## How the script fits together

1. **Collection:** two passes through `Read-Events`. The first takes levels 1–3 (critical, error, warning) from each `-LogName`. The second picks specific security-relevant event IDs, mostly informational ones that the level filter would miss. The second pass does not depend on `-LogName`. Read failures are collected in `$problems` and shown in the report and console instead of stopping the run.
2. **Aggregation:** `ConvertTo-SummaryRow` groups by log, provider, ID and level, and keeps the newest message plus count and first/last time. `$hints` (keyed `"Provider|Id"`) adds explanation pairs; `$noise` (same key format) marks rows hidden by default.
3. **Rendering:** the HTML, CSS and JS live in one expandable here-string, so a literal `$` or backtick in the CSS/JS must be escaped.

A category is a number 0–3 (index into `$kinds`), which drives the CSS classes `k0`–`k3`, the `data-k` row attributes and the card filter checkboxes. Adding a category means updating `$kinds`, the `$cards` loop, the level-to-number map in `ConvertTo-SummaryRow` and the CSS together. The JS sorting and filtering also relies on the table's column order and on `data-sort` / `data-noise`.
