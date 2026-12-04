# WinLogSummary

[Български](#български) · [English](#english)

## Български

Леко обобщение на Windows логовете в един HTML отчет. Скриптът само чете логовете и не променя нищо по системата.

### Възможности

- Критични събития, грешки и предупреждения от System и Application, групирани и преброени.
- Събития, важни за сигурността: нова услуга, изчистен лог, а като администратор и неуспешни входове, промени по потребители и групи и др.
- Кратки обяснения за често срещани събития; известният шум е скрит по подразбиране.
- Търсене, филтриране по вид и сортиране в отчета.

### Употреба

Изисква Windows с Windows PowerShell 5.1. Щракни два пъти върху `Run.cmd` или:

```powershell
.\Run.cmd 7                                   # последните 7 дни
powershell -NoProfile -ExecutionPolicy Bypass -File .\Get-LogSummary.ps1 -Days 7 -NoOpen
```

| Параметър | По подразбиране | Описание |
|---|---|---|
| `-Days` | `1` | Колко дни назад (1–365) |
| `-LogName` | `System`, `Application` | Кои логове да се обобщят |
| `-OutDir` | `.\reports` | Къде да се запише отчетът |
| `-NoOpen` | | Не отваряй отчета автоматично |

Събитията от Security лога се включват само при стартиране като администратор.

**Внимание:** отчетът съдържа името на компютъра и текст от логовете. Прегледай го, преди да го споделиш.

## English

A lightweight summary of the Windows event logs in a single HTML report. The script only reads the logs and changes nothing on the system.

The report and console messages are in Bulgarian.

### Features

- Critical events, errors and warnings from System and Application, grouped and counted.
- Security-relevant events: new service, cleared log, and, when run as administrator, failed logons, user and group changes and more.
- Short explanations for common events; known noise is hidden by default.
- Search, filtering by category and sorting in the report.

### Usage

Requires Windows with Windows PowerShell 5.1. Double-click `Run.cmd`, or:

```powershell
.\Run.cmd 7                                   # last 7 days
powershell -NoProfile -ExecutionPolicy Bypass -File .\Get-LogSummary.ps1 -Days 7 -NoOpen
```

| Parameter | Default | Description |
|---|---|---|
| `-Days` | `1` | How many days back (1–365) |
| `-LogName` | `System`, `Application` | Which logs to summarize |
| `-OutDir` | `.\reports` | Where to save the report |
| `-NoOpen` | | Do not open the report automatically |

Security log events are included only when run as administrator.

**Note:** the report contains the computer name and log text. Review it before sharing.

## License / Лиценз

[MIT](LICENSE)
