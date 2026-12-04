<#
.SYNOPSIS
  Леко обобщение на Windows логовете в един HTML отчет. Само чете, не променя нищо.
.PARAMETER Days
  Колко дни назад (по подразбиране 1).
.PARAMETER LogName
  Кои логове (по подразбиране System и Application).
.PARAMETER OutDir
  Къде да се запише отчетът (по подразбиране .\reports).
.PARAMETER NoOpen
  Не отваряй отчета автоматично.
.EXAMPLE
  .\Get-LogSummary.ps1
  .\Get-LogSummary.ps1 -Days 7
.NOTES
  Събитията от Security лога се включват само ако скриптът е пуснат като администратор.
#>
[CmdletBinding()]
param(
    [ValidateRange(1, 365)][int]$Days = 1,
    [string[]]$LogName = @('System', 'Application'),
    [string]$OutDir,
    [switch]$NoOpen
)
$ErrorActionPreference = 'Stop'
# В Windows PowerShell 5.1 $PSScriptRoot е празна в param(), затова се задава тук.
if (-not $OutDir) { $OutDir = Join-Path $PSScriptRoot 'reports' }
$start = (Get-Date).AddDays(-$Days)

# Обяснения за често срещани събития. Ключ: "Източник|Id". Добавяй свободно.
$hints = @{
    'Microsoft-Windows-DistributedCOM|10016'                = 'Обикновено безобиден шум (права на COM компоненти).'
    'Microsoft-Windows-Resource-Exhaustion-Detector|2004'   = 'Недостиг на виртуална памет. Виж кои програми са изброени в съобщението.'
    'Microsoft-Windows-Kernel-Power|41'                     = 'Рестарт без нормално изключване (ток, забиване, хардуер).'
    'EventLog|6008'                                         = 'Предишното изключване е било неочаквано.'
    'Microsoft-Windows-WER-SystemErrorReporting|1001'       = 'Син екран (BSOD).'
    'Microsoft-Windows-WHEA-Logger|17'                      = 'Коригирана хардуерна грешка (често PCIe).'
    'Microsoft-Windows-WHEA-Logger|18'                      = 'Фатална хардуерна грешка.'
    'Microsoft-Windows-WHEA-Logger|19'                      = 'Коригирана хардуерна грешка (процесор).'
    'disk|7'                                                = 'Лош сектор на диск. Провери диска и направи архив.'
    'disk|51'                                               = 'Грешка при страниране към диск.'
    'disk|153'                                              = 'Дискова операция е повторена. При чести случаи провери диска и кабела.'
    'Microsoft-Windows-Ntfs|55'                             = 'Повредена файлова система. Пусни chkdsk.'
    'Service Control Manager|7000'                          = 'Услуга не е успяла да стартира.'
    'Service Control Manager|7031'                          = 'Услуга е спряла неочаквано.'
    'Service Control Manager|7034'                          = 'Услуга е спряла неочаквано.'
    'Service Control Manager|7045'                          = 'Инсталирана е нова услуга. Провери дали я познаваш.'
    'Application Error|1000'                                = 'Срив на приложение.'
    'Application Hang|1002'                                 = 'Приложение е спряло да отговаря.'
    '.NET Runtime|1022'                                     = 'Неуспешно закачане на profiler към .NET процес.'
    '.NET Runtime|1026'                                     = 'Срив на .NET приложение (необработено изключение).'
    'Tcpip|4231'                                            = 'Свършили са свободните временни TCP портове.'
    'Microsoft-Windows-Eventlog|104'                        = 'Изчистен е лог. Провери кой го е направил.'
    'Microsoft-Windows-Eventlog|1102'                       = 'Изчистен е Security логът. Провери кой го е направил.'
    'Microsoft-Windows-Security-Auditing|4625'              = 'Неуспешен опит за вход.'
    'Microsoft-Windows-Security-Auditing|4697'              = 'Инсталирана е нова услуга.'
    'Microsoft-Windows-Security-Auditing|4719'              = 'Променена е одит политиката.'
    'Microsoft-Windows-Security-Auditing|4720'              = 'Създаден е потребител.'
    'Microsoft-Windows-Security-Auditing|4726'              = 'Изтрит е потребител.'
    'Microsoft-Windows-Security-Auditing|4728'              = 'Добавен е член в глобална група със сигурностни права.'
    'Microsoft-Windows-Security-Auditing|4732'              = 'Добавен е член в локална група (напр. Administrators).'
    'Microsoft-Windows-Security-Auditing|4740'              = 'Заключен акаунт.'
}
$noise = @('Microsoft-Windows-DistributedCOM|10016')

$problems = New-Object System.Collections.Generic.List[string]

function Read-Events([hashtable]$Filter) {
    try { Get-WinEvent -FilterHashtable $Filter }
    catch {
        if ($_.FullyQualifiedErrorId -notlike 'NoMatchingEventsFound*') {
            $problems.Add("Логът '$($Filter.LogName)' не можа да се прочете: $($_.Exception.Message)")
        }
    }
}

function ConvertTo-SummaryRow($Events, [string]$Category) {
    $Events | Group-Object LogName, ProviderName, Id, Level | ForEach-Object {
        $sorted = @($_.Group | Sort-Object TimeCreated -Descending)
        $last = $sorted[0]
        $message = "$($last.Message)".Trim()
        if (-not $message) { $message = '(няма описание: ' + (($last.Properties | ForEach-Object { $_.Value }) -join '; ') + ')' }
        $kind = $Category
        if (-not $kind) { $kind = @{ 1 = 'Критично'; 2 = 'Грешка'; 3 = 'Предупреждение' }[[int]$last.Level] }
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
            Hint    = $hints[$key]
            Noise   = $noise -contains $key
        }
    }
}

Write-Host "Чета логовете (дни назад: $Days)..." -ForegroundColor Cyan
$rows = @()
foreach ($log in $LogName) {
    $rows += @(ConvertTo-SummaryRow (Read-Events @{ LogName = $log; Level = 1, 2, 3; StartTime = $start }) '')
}

# Събития, важни за сигурността (повечето са "информационни" и горният филтър ги пропуска)
$security = @()
$security += @(Read-Events @{ LogName = 'System'; ProviderName = 'Service Control Manager'; Id = 7045; StartTime = $start })
$security += @(Read-Events @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Eventlog'; Id = 104; StartTime = $start })
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
    $security += @(Read-Events @{ LogName = 'Security'; Id = 1102, 4625, 4697, 4719, 4720, 4726, 4728, 4732, 4740; StartTime = $start })
}
else {
    $problems.Add('Security логът е пропуснат: пусни като администратор, за да бъде включен.')
}
$rows += @(ConvertTo-SummaryRow $security 'Сигурност')

$order = @{ 'Критично' = 0; 'Сигурност' = 1; 'Грешка' = 2; 'Предупреждение' = 3 }
$rows = @($rows | Sort-Object @{ Expression = { $order[$_.Kind] } }, @{ Expression = 'Count'; Descending = $true })

# ---------- HTML ----------
# Текстът от логовете е чуждо съдържание: всичко минава през HtmlEncode.
function Enc($value) { [System.Net.WebUtility]::HtmlEncode("$value") }

$cards = foreach ($kind in 'Критично', 'Сигурност', 'Грешка', 'Предупреждение') {
    $sum = ($rows | Where-Object Kind -eq $kind | Measure-Object Count -Sum).Sum
    "<label class='card k$($order[$kind])'><input type='checkbox' class='kind' value='$($order[$kind])' checked><b>$([int]$sum)</b><span>$kind</span></label>"
}

$body = foreach ($r in $rows) {
    $firstLine = ($r.Message -split "`r?`n")[0]
    if ($firstLine.Length -gt 140) { $firstLine = $firstLine.Substring(0, 140) + '…' }
    $hint = if ($r.Hint) { "<div class='hint'>$(Enc $r.Hint)</div>" } else { '' }
    @"
<tr data-k='$($order[$r.Kind])' data-noise='$([int]$r.Noise)'>
<td><span class='tag k$($order[$r.Kind])'>$($r.Kind)</span></td>
<td class='num'>$($r.Count)</td>
<td>$(Enc $r.Source)<small>$(Enc $r.Log) · ID $($r.Id)</small></td>
<td class='time' data-sort='$($r.Last.ToString('s'))'>$($r.Last.ToString('dd.MM HH:mm'))<small>от $($r.First.ToString('dd.MM HH:mm'))</small></td>
<td>$hint<details><summary>$(Enc $firstLine)</summary><pre>$(Enc $r.Message)</pre></details></td>
</tr>
"@
}

$notes = ($problems | ForEach-Object { "<p class='note'>$(Enc $_)</p>" }) -join "`n"
$empty = if ($rows.Count -eq 0) { "<p class='note'>Няма намерени събития за периода.</p>" } else { '' }

$html = @"
<!doctype html>
<html lang="bg"><head><meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; script-src 'unsafe-inline'">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Обобщение на логовете - $(Enc $env:COMPUTERNAME)</title>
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
</style></head><body>
<h1>Обобщение на Windows логовете</h1>
<div class="sub">$(Enc $env:COMPUTERNAME) · от $($start.ToString('dd.MM.yyyy HH:mm')) до $((Get-Date).ToString('dd.MM.yyyy HH:mm')) · $($rows.Count) различни събития</div>
<div class="cards">$($cards -join '')</div>
$notes
<div class="bar"><input id="q" type="search" placeholder="Търси по източник, ID или текст...">
<label><input id="noise" type="checkbox" checked> Скрий известния шум</label><span id="shown" class="sub"></span></div>
$empty
<table><thead><tr><th>Вид</th><th>Брой</th><th>Източник</th><th>Последно</th><th>Съобщение (клик за целия текст)</th></tr></thead>
<tbody>
$($body -join "`n")
</tbody></table>
<script>
const rows=[...document.querySelectorAll('tbody tr')],q=document.getElementById('q'),noise=document.getElementById('noise');
function filter(){
  const on=new Set([...document.querySelectorAll('.kind:checked')].map(c=>c.value)),s=q.value.toLowerCase();
  let n=0;
  for(const r of rows){
    const ok=on.has(r.dataset.k)&&!(noise.checked&&r.dataset.noise==='1')&&r.textContent.toLowerCase().includes(s);
    r.hidden=!ok;if(ok)n++;
  }
  document.getElementById('shown').textContent='Показани: '+n+' от '+rows.length;
}
document.addEventListener('input',filter);
document.querySelectorAll('th').forEach((th,i)=>th.onclick=()=>{
  const dir=th.dataset.dir==='1'?-1:1;th.dataset.dir=dir;
  const val=r=>i===0?r.dataset.k:(r.cells[i].dataset.sort||r.cells[i].textContent.trim());
  const body=document.querySelector('tbody');
  [...rows].sort((a,b)=>dir*val(a).localeCompare(val(b),'bg',{numeric:true})).forEach(r=>body.appendChild(r));
});
filter();
</script>
</body></html>
"@

New-Item -ItemType Directory -Path $OutDir -Force | Out-Null
$file = Join-Path (Resolve-Path -LiteralPath $OutDir) "LogSummary-$(Get-Date -Format 'yyyyMMdd-HHmmss').html"
[System.IO.File]::WriteAllText($file, $html, (New-Object System.Text.UTF8Encoding $true))

$rows | Where-Object { -not $_.Noise } | Select-Object -First 10 Kind, Count, Source, Id | Format-Table -AutoSize | Out-Host
$problems | ForEach-Object { Write-Warning $_ }
Write-Host "Отчет: $file" -ForegroundColor Green
if (-not $NoOpen) { Invoke-Item -LiteralPath $file }
