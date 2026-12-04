# WinLogSummary

![License](https://img.shields.io/github/license/svetlyobg/WinLogSummary)
![GitHub repo size](https://img.shields.io/github/repo-size/svetlyobg/WinLogSummary)
![GitHub top language](https://img.shields.io/github/languages/top/svetlyobg/WinLogSummary)
![GitHub language count](https://img.shields.io/github/languages/count/svetlyobg/WinLogSummary)
![GitHub pull requests](https://img.shields.io/github/issues-pr/svetlyobg/WinLogSummary)
![GitHub issues](https://img.shields.io/github/issues/svetlyobg/WinLogSummary)
![Twitter Follow](https://img.shields.io/twitter/follow/svkosev?style=social)

[Български](#български) · [English](#english)

![HTML report / HTML отчет](docs/screenshot.png)

## Български

Леко обобщение на Windows логовете в един HTML отчет. Скриптът само чете логовете и не променя нищо по системата.

### Възможности

- Критични събития, грешки и предупреждения от System и Application, групирани и преброени.
- Събития, важни за сигурността: нова услуга, изчистен лог, а като администратор и неуспешни входове, промени по потребители и групи и др.
- Кратки обяснения за често срещани събития; известният шум е скрит по подразбиране.
- Търсене, филтриране по вид и сортиране в отчета.
- Отчетът е на английски по подразбиране и има бутон за превключване на български.

### Употреба

Изисква Windows с Windows PowerShell 5.1. Щракни два пъти върху `Run.cmd` или:

```powershell
.\Run.cmd 7                                   # последните 7 дни
.\Run.cmd 7 bg                                # на български
powershell -NoProfile -ExecutionPolicy Bypass -File .\Get-LogSummary.ps1 -Days 7
```

| Параметър | По подразбиране | Описание |
|---|---|---|
| `-Days` | `1` | Колко дни назад (1–365) |
| `-LogName` | `System`, `Application` | Кои логове да се обобщят |
| `-OutDir` | `.\reports` | Къде да се запише отчетът |
| `-Language` | `en` | `en` или `bg`: език на конзолата и начален език на отчета |
| `-NoOpen` | | Не отваряй отчета автоматично |

Съобщенията от Windows се вземат на езика от `-Language`, когато Windows го поддържа. Бутонът EN/BG в отчета не ги превежда.

Събитията от Security лога се включват само при стартиране като администратор.

**Внимание:** отчетът съдържа името на компютъра и текст от логовете. Прегледай го, преди да го споделиш.

## English

A lightweight summary of the Windows event logs in a single HTML report. The script only reads the logs and changes nothing on the system.

### Features

- Critical events, errors and warnings from System and Application, grouped and counted.
- Security-relevant events: new service, cleared log, and, when run as administrator, failed logons, user and group changes and more.
- Short explanations for common events; known noise is hidden by default.
- Search, filtering by category and sorting in the report.
- The report is in English by default, with a switch to Bulgarian.

### Usage

Requires Windows with Windows PowerShell 5.1. Double-click `Run.cmd`, or:

```powershell
.\Run.cmd 7                                   # last 7 days
.\Run.cmd 7 bg                                # in Bulgarian
powershell -NoProfile -ExecutionPolicy Bypass -File .\Get-LogSummary.ps1 -Days 7
```

| Parameter | Default | Description |
|---|---|---|
| `-Days` | `1` | How many days back (1–365) |
| `-LogName` | `System`, `Application` | Which logs to summarize |
| `-OutDir` | `.\reports` | Where to save the report |
| `-Language` | `en` | `en` or `bg`: console language and initial report language |
| `-NoOpen` | | Do not open the report automatically |

Windows event messages are read in the `-Language` language when Windows has it. The EN/BG switch in the report does not translate them.

Security log events are included only when run as administrator.

**Note:** the report contains the computer name and log text. Review it before sharing.

## License / Лиценз

[MIT](LICENSE)
