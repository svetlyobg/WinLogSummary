<#
.SYNOPSIS
  Lightweight summary of the Windows event logs in one HTML report. Read-only.
.PARAMETER Days
  How many days back (default 1).
.PARAMETER LogName
  Which logs (default System and Application).
.PARAMETER OutDir
  Where to save the report (default .\reports).
.PARAMETER Language
  en (default) or bg: console language and the initial language of the report.
  The report also has an EN/BG switch.
.PARAMETER NoOpen
  Do not open the report automatically.
.EXAMPLE
  .\Get-LogSummary.ps1
  .\Get-LogSummary.ps1 -Days 7 -Language bg
.NOTES
  Security log events are included only when the script runs as administrator.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 365)][int]$Days = 1,
    [string[]]$LogName = @('System', 'Application'),
    [string]$OutDir,
    [ValidateSet('en', 'bg')][string]$Language = 'en',
    [switch]$NoOpen
)
$ErrorActionPreference = 'Stop'
$Language = $Language.ToLower()
# $PSScriptRoot is empty inside param() in Windows PowerShell 5.1, so set it here.
if (-not $OutDir) { $OutDir = Join-Path $PSScriptRoot 'reports' }
$start = (Get-Date).AddDays(-$Days)

# Explanations for common events. Key: "Provider|Id", value: English, Bulgarian.
$hints = @{
    'Microsoft-Windows-DistributedCOM|10016'                = @('Usually harmless noise (COM component permissions).', 'Обикновено безобиден шум (права на COM компоненти).')
    'Microsoft-Windows-Resource-Exhaustion-Detector|2004'   = @('Low virtual memory. See which programs the message lists.', 'Недостиг на виртуална памет. Виж кои програми са изброени в съобщението.')
    'Microsoft-Windows-Kernel-Power|41'                     = @('Restart without a clean shutdown (power, freeze, hardware).', 'Рестарт без нормално изключване (ток, забиване, хардуер).')
    'EventLog|6008'                                         = @('The previous shutdown was unexpected.', 'Предишното изключване е било неочаквано.')
    'Microsoft-Windows-WER-SystemErrorReporting|1001'       = @('Blue screen (BSOD).', 'Син екран (BSOD).')
    'Microsoft-Windows-WHEA-Logger|17'                      = @('Corrected hardware error (often PCIe).', 'Коригирана хардуерна грешка (често PCIe).')
    'Microsoft-Windows-WHEA-Logger|18'                      = @('Fatal hardware error.', 'Фатална хардуерна грешка.')
    'Microsoft-Windows-WHEA-Logger|19'                      = @('Corrected hardware error (processor).', 'Коригирана хардуерна грешка (процесор).')
    'disk|7'                                                = @('Bad disk sector. Check the disk and make a backup.', 'Лош сектор на диск. Провери диска и направи архив.')
    'disk|51'                                               = @('Error while paging to disk.', 'Грешка при страниране към диск.')
    'disk|153'                                              = @('A disk operation was retried. If frequent, check the disk and cable.', 'Дискова операция е повторена. При чести случаи провери диска и кабела.')
    'Microsoft-Windows-Ntfs|55'                             = @('Corrupted file system. Run chkdsk.', 'Повредена файлова система. Пусни chkdsk.')
    'Service Control Manager|7000'                          = @('A service failed to start.', 'Услуга не е успяла да стартира.')
    'Service Control Manager|7031'                          = @('A service stopped unexpectedly.', 'Услуга е спряла неочаквано.')
    'Service Control Manager|7034'                          = @('A service stopped unexpectedly.', 'Услуга е спряла неочаквано.')
    'Service Control Manager|7045'                          = @('A new service was installed. Check that you recognise it.', 'Инсталирана е нова услуга. Провери дали я познаваш.')
    'Application Error|1000'                                = @('Application crash.', 'Срив на приложение.')
    'Application Hang|1002'                                 = @('An application stopped responding.', 'Приложение е спряло да отговаря.')
    '.NET Runtime|1022'                                     = @('Failed to attach a profiler to a .NET process.', 'Неуспешно закачане на profiler към .NET процес.')
    '.NET Runtime|1026'                                     = @('.NET application crash (unhandled exception).', 'Срив на .NET приложение (необработено изключение).')
    'Tcpip|4231'                                            = @('No free ephemeral TCP ports left.', 'Свършили са свободните временни TCP портове.')
    'Microsoft-Windows-Eventlog|104'                        = @('A log was cleared. Check who did it.', 'Изчистен е лог. Провери кой го е направил.')
    'Microsoft-Windows-Eventlog|1102'                       = @('The Security log was cleared. Check who did it.', 'Изчистен е Security логът. Провери кой го е направил.')
    'Microsoft-Windows-Security-Auditing|4625'              = @('Failed logon attempt.', 'Неуспешен опит за вход.')
    'Microsoft-Windows-Security-Auditing|4697'              = @('A new service was installed.', 'Инсталирана е нова услуга.')
    'Microsoft-Windows-Security-Auditing|4719'              = @('The audit policy was changed.', 'Променена е одит политиката.')
    'Microsoft-Windows-Security-Auditing|4720'              = @('A user was created.', 'Създаден е потребител.')
    'Microsoft-Windows-Security-Auditing|4726'              = @('A user was deleted.', 'Изтрит е потребител.')
    'Microsoft-Windows-Security-Auditing|4728'              = @('A member was added to a security-enabled global group.', 'Добавен е член в глобална група със сигурностни права.')
    'Microsoft-Windows-Security-Auditing|4732'              = @('A member was added to a local group (e.g. Administrators).', 'Добавен е член в локална група (напр. Administrators).')
    'Microsoft-Windows-Security-Auditing|4740'              = @('An account was locked out.', 'Заключен акаунт.')
}
$noise = @('Microsoft-Windows-DistributedCOM|10016')

$problems = New-Object System.Collections.Generic.List[object]

# Every translatable text is a pair: English, Bulgarian.
$li = @{ en = 0; bg = 1 }[$Language]
$kinds = @(
    @('Critical', 'Критично'),
    @('Security', 'Сигурност'),
    @('Error', 'Грешка'),
    @('Warning', 'Предупреждение')
)

# Windows renders event messages in the thread's UI language, so match it to -Language.
# If this is not possible, messages stay in the Windows display language.
try {
    Add-Type -Namespace LogSummary -Name Native -MemberDefinition '[DllImport("kernel32.dll")] public static extern ushort SetThreadUILanguage(ushort langId);'
    [void][LogSummary.Native]::SetThreadUILanguage(@(0x0409, 0x0402)[$li])
}
catch { Write-Verbose "Could not set the message language: $($_.Exception.Message)" }

function Read-Events([hashtable]$Filter) {
    try { Get-WinEvent -FilterHashtable $Filter }
    catch {
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') {
            $problems.Add(@("Could not read the '$($Filter.LogName)' log: $($_.Exception.Message)", "Логът '$($Filter.LogName)' не можа да се прочете: $($_.Exception.Message)"))
        }
    }
}

function ConvertTo-SummaryRow($Events, $Category) {
    $Events | Group-Object LogName, ProviderName, Id, Level | ForEach-Object {
        $sorted = @($_.Group | Sort-Object TimeCreated -Descending)
        $last = $sorted[0]
        $message = "$($last.Message)".Trim()
        $details = ''
        if (-not $message) { $details = ($last.Properties | ForEach-Object { $_.Value }) -join '; ' }
        $kind = $Category
        if ($null -eq $kind) { $kind = @{ 1 = 0; 2 = 2; 3 = 3 }[[int]$last.Level] }
        $key = "$($last.ProviderName)|$($last.Id)"
        [pscustomobject]@{
            Kind    = $kind
            Count   = $_.Count
            Log     = $last.LogName
            Source  = $last.ProviderName
            Id      = $last.Id
            First   = $sorted[-1].TimeCreated
            Last    = $last.TimeCreated
            Message = $message
            Details = $details
            Hint    = $hints[$key]
            Noise   = $noise -contains $key
        }
    }
}

Write-Host (@("Reading the logs (days back: $Days)...", "Чета логовете (дни назад: $Days)...")[$li]) -ForegroundColor Cyan
$rows = @()
foreach ($log in $LogName) {
    $rows += @(ConvertTo-SummaryRow (Read-Events @{ LogName = $log; Level = 1, 2, 3; StartTime = $start }) $null)
}

# Security-relevant events (most are "information" level, so the filter above misses them)
$security = @()
$security += @(Read-Events @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7045; StartTime = $start })
$security += @(Read-Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Eventlog'; Id = 104; StartTime = $start })
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    $security += @(Read-Events @{ LogName = 'Security'; Id = 1102, 4625, 4697, 4719, 4720, 4726, 4728, 4732, 4740; StartTime = $start })
}
else {
    $problems.Add(@('The Security log was skipped: run as administrator to include it.', 'Security логът е пропуснат: пусни като администратор, за да бъде включен.'))
}
$rows += @(ConvertTo-SummaryRow $security 1)

$rows = @($rows | Sort-Object Kind, @{ Expression = 'Count'; Descending = $true })

# ---------- HTML ----------
# Log text is untrusted content: everything goes through HtmlEncode.
function Enc($value) { [System.Net.WebUtility]::HtmlEncode("$value") }
# Both languages are written to the report; CSS shows the selected one.
function Bi($en, $bg) { "<span class='l-en'>$(Enc $en)</span><span class='l-bg'>$(Enc $bg)</span>" }

$cards = foreach ($k in 0..3) {
    $sum = ($rows | Where-Object Kind -eq $k | Measure-Object Count -Sum).Sum
    "<label class='card k$k'><input type='checkbox' class='kind' value='$k' checked><b>$([int]$sum)</b>$(Bi $kinds[$k][0] $kinds[$k][1])</label>"
}

$body = foreach ($r in $rows) {
    if ($r.Message) {
        $firstLine = ($r.Message -split "`r?`n")[0]
        if ($firstLine.Length -gt 140) { $firstLine = $firstLine.Substring(0, 140) + '…' }
        $summary = Enc $firstLine
        $full = Enc $r.Message
    }
    else {
        $summary = Bi '(no description)' '(няма описание)'
        $full = Enc $r.Details
    }
    $hint = if ($r.Hint) { "<div class='hint'>$(Bi $r.Hint[0] $r.Hint[1])</div>" } else { '' }
    @"
<tr data-k='$($r.Kind)' data-noise='$([int]$r.Noise)'>
<td><span class='tag k$($r.Kind)'>$(Bi $kinds[$r.Kind][0] $kinds[$r.Kind][1])</span></td>
<td class='num'>$($r.Count)</td>
<td>$(Enc $r.Source)<small>$(Enc $r.Log) · ID $($r.Id)</small></td>
<td class='time' data-sort='$($r.Last.ToString('s'))'>$($r.Last.ToString('dd.MM HH:mm'))<small>$(Bi 'since' 'от') $($r.First.ToString('dd.MM HH:mm'))</small></td>
<td>$hint<details><summary>$summary</summary><pre>$full</pre></details></td>
</tr>
"@
}

$notes = ($problems | ForEach-Object { "<p class='note'>$(Bi $_[0] $_[1])</p>" }) -join "`n"
$empty = if ($rows.Count -eq 0) { "<p class='note'>$(Bi 'No events found for the period.' 'Няма намерени събития за периода.')</p>" } else { '' }
$from = $start.ToString('dd.MM.yyyy HH:mm')
$to = (Get-Date).ToString('dd.MM.yyyy HH:mm')

$html = @"
<!doctype html>
<html lang="$Language"><head><meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Log summary - $(Enc $env:COMPUTERNAME)</title>
<style>
:root{color-scheme:light dark;--bg:#f6f7f9;--fg:#1c2128;--box:#fff;--line:#dde1e6;--dim:#667}
@media(prefers-color-scheme:dark){:root{--bg:#15181d;--fg:#e4e7eb;--box:#1e2229;--line:#333a44;--dim:#9aa3ad}}
body{font:14px/1.45 "Segoe UI",sans-serif;background:var(--bg);color:var(--fg);margin:24px}
h1{font-size:20px;margin:0}.sub,small{color:var(--dim)}small{display:block;font-size:12px}
.cards{display:flex;gap:10px;flex-wrap:wrap;margin:16px 0}
.card{background:var(--box);border:1px solid var(--line);border-left:5px solid;border-radius:8px;padding:8px 16px;cursor:pointer;min-width:130px}
.card b{font-size:22px;margin-right:8px}.card:has(input:not(:checked)){opacity:.4}.card input{display:none}
.k0{border-color:#b3003c}.k1{border-color:#7a4fd0}.k2{border-color:#d9480f}.k3{border-color:#c99a00}
.bar{display:flex;gap:16px;align-items:center;flex-wrap:wrap;margin-bottom:10px}
#q{flex:1;min-width:220px;padding:8px 10px;border:1px solid var(--line);border-radius:6px;background:var(--box);color:var(--fg)}
table{width:100%;border-collapse:collapse;background:var(--box);border:1px solid var(--line)}
th,td{padding:8px 10px;border-bottom:1px solid var(--line);text-align:left;vertical-align:top}
th{cursor:pointer;user-select:none;white-space:nowrap}
.num{text-align:right;font-weight:600}.time{white-space:nowrap}
.tag{border:1px solid;border-left-width:4px;border-radius:4px;padding:1px 6px;font-size:12px;white-space:nowrap}
.hint{font-weight:600;margin-bottom:2px}summary{cursor:pointer;overflow-wrap:anywhere}
pre{white-space:pre-wrap;overflow-wrap:anywhere;background:var(--bg);padding:8px;border-radius:6px}
.note{border:1px dashed var(--line);border-radius:6px;padding:8px 12px}
html[lang=en] .l-bg,html[lang=bg] .l-en{display:none}
.lang{float:right}.lang button{font:inherit;padding:4px 10px;border:1px solid var(--line);background:var(--box);color:var(--fg);cursor:pointer}
.lang button[aria-pressed=true]{background:var(--fg);color:var(--bg)}
</style></head><body>
<div class="lang"><button type="button" data-lang="en">EN</button><button type="button" data-lang="bg">BG</button></div>
<h1>$(Bi 'Windows log summary' 'Обобщение на Windows логовете')</h1>
<div class="sub">$(Enc $env:COMPUTERNAME) · $(Bi "from $from to $to · distinct events: $($rows.Count)" "от $from до $to · различни събития: $($rows.Count)")</div>
<div class="cards">$($cards -join '')</div>
$notes
<div class="bar"><input id="q" type="search">
<label><input id="noise" type="checkbox" checked> $(Bi 'Hide known noise' 'Скрий известния шум')</label><span id="shown" class="sub"></span></div>
$empty
<table><thead><tr><th>$(Bi 'Type' 'Вид')</th><th>$(Bi 'Count' 'Брой')</th><th>$(Bi 'Source' 'Източник')</th><th>$(Bi 'Last' 'Последно')</th><th>$(Bi 'Message (click for full text)' 'Съобщение (клик за целия текст)')</th></tr></thead>
<tbody>
$($body -join "`n")
</tbody></table>
<script>
const computer=document.title.replace('Log summary - ','');
const rows=[...document.querySelectorAll('tbody tr')],q=document.getElementById('q'),noise=document.getElementById('noise');
const text={
  en:{title:'Log summary',search:'Search by source, ID or text...',shown:(n,t)=>'Shown: '+n+' of '+t},
  bg:{title:'Обобщение на логовете',search:'Търси по източник, ID или текст...',shown:(n,t)=>'Показани: '+n+' от '+t}
};
const root=document.documentElement,buttons=[...document.querySelectorAll('.lang button')];
function setLang(lang){
  root.lang=lang;
  document.title=text[lang].title+' - '+computer;
  q.placeholder=text[lang].search;
  buttons.forEach(b=>b.setAttribute('aria-pressed',b.dataset.lang===lang));
  filter();
}
function filter(){
  const on=new Set([...document.querySelectorAll('.kind:checked')].map(c=>c.value)),s=q.value.toLowerCase();
  let n=0;
  for(const r of rows){
    const ok=on.has(r.dataset.k)&&!(noise.checked&&r.dataset.noise==='1')&&r.textContent.toLowerCase().includes(s);
    r.hidden=!ok;if(ok)n++;
  }
  document.getElementById('shown').textContent=text[root.lang].shown(n,rows.length);
}
document.addEventListener('input',filter);
document.querySelectorAll('th').forEach((th,i)=>th.onclick=()=>{
  const dir=th.dataset.dir==='1'?-1:1;th.dataset.dir=dir;
  const val=r=>i===0?r.dataset.k:i===4?r.querySelector('summary').textContent:(r.cells[i].dataset.sort||r.cells[i].textContent.trim());
  const body=document.querySelector('tbody');
  [...rows].sort((a,b)=>dir*val(a).localeCompare(val(b),root.lang,{numeric:true})).forEach(r=>body.appendChild(r));
});
buttons.forEach(b=>b.onclick=()=>setLang(b.dataset.lang));
setLang(root.lang);
</script>
</body></html>
"@

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$file = Join-Path (Resolve-Path -LiteralPath $OutDir) "LogSummary-$(Get-Date -Format 'yyyyMMdd-HHmmss').html"
[System.IO.File]::WriteAllText($file, $html, (New-Object System.Text.UTF8Encoding $true))

$rows | Where-Object { -not $_.Noise } | Select-Object -First 10 @{ Name = @('Type', 'Вид')[$li]; Expression = { $kinds[$_.Kind][$li] } }, @{ Name = @('Count', 'Брой')[$li]; Expression = 'Count' }, @{ Name = @('Source', 'Източник')[$li]; Expression = 'Source' }, Id | Format-Table -AutoSize | Out-Host
$problems | ForEach-Object { Write-Warning $_[$li] }
Write-Host "$(@('Report', 'Отчет')[$li]): $file" -ForegroundColor Green
if (-not $NoOpen) { Invoke-Item -LiteralPath $file }
