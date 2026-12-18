# Сборка из исходников

[Назад к README](../../README.ru.md) · [English](../BUILD.md)

## Требования

- Windows 10 или Windows 11.
- Windows PowerShell 5.1.
- [Inno Setup 6](https://jrsoftware.org/isinfo.php) (репозиторий собран на 6.7.3; подойдёт актуальная версия Inno Setup 6).
- Необязательно: локальная копия Dell Command | PowerShell Provider, если у вас есть право её распространять.

.NET SDK, Node.js и другие среды выполнения не нужны.

## Структура репозитория

```text
BatteryLimit/
├── src/
│   ├── BatteryLimit.ps1
│   ├── BatteryLimit.strings.psd1
│   └── BatteryLimit.ico
├── installer/
│   ├── BatteryLimit-Setup.iss
│   └── build.ps1
├── docs/
├── third_party/
├── .github/
└── ...
```

## Сборка

Из корня репозитория:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

Скрипт:

1. Разбирает `src\BatteryLimit.ps1` и все встроенные вендорские скрипты.
2. Загружает `src\BatteryLimit.strings.psd1` и проверяет совпадение наборов ключей русского и английского словарей.
3. Проверяет, что все ссылки на ключи локализации существуют.
4. Находит Inno Setup 6.
5. Компилирует `installer\BatteryLimit-Setup.iss`.
6. Выводит путь к установщику и SHA-256.

Результат:

```text
dist\BatteryLimit-Setup-1.0.exe
```

Папка `dist` игнорируется Git.

## Необязательный модуль Dell

По умолчанию сборка не включает Dell Command | PowerShell Provider. Для Dell-ноутбуков модуль может быть установлен пользователем отдельно.

Если у вас есть право на распространение модуля, передайте папку с `DellBIOSProvider.psd1`:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1 -DellProviderPath "C:\path\to\DellBIOSProvider"
```

Также можно положить модуль в `third_party\DellBIOSProvider\` (игнорируется Git). Скрипт установщика включает его, только если он присутствует. Установщик копирует модуль в:

```text
C:\Program Files\WindowsPowerShell\Modules\DellBIOSProvider
```

Модуль — проприетарное ПО Dell. См. [third_party/README.md](../../third_party/README.md) и [THIRD-PARTY.md](../../THIRD-PARTY.md).

## Запуск из исходников

Скрипт можно запустить без сборки установщика. Он сам запросит повышение прав:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File src\BatteryLimit.ps1
```

Скрипту нужны соседние файлы `BatteryLimit.strings.psd1` и `BatteryLimit.ico` в той же папке.

## Обновление версии

Обновите версию во всех видимых местах:

- `$script:AppVersion` в `src\BatteryLimit.ps1`;
- `MyAppVersion` и значения `VersionInfo*` в `installer\BatteryLimit-Setup.iss`;
- `README.md`, `README.ru.md` и документацию, где указана версия;
- `CHANGELOG.md`.

Для обновлений используется тот же AppId. Не меняйте его.

## Локализация

- Строки находятся в `src\BatteryLimit.strings.psd1` в таблицах `ru` и `en`.
- Наборы ключей обеих таблиц должны совпадать.
- В строках формата используются `{0}`, `{1}`, `{2}`.
- Фоновые пространства выполнения получают выбранную таблицу языка как `$Text`; основной UI использует `$script:T`.
- Язык приложения хранится в `%APPDATA%\BatteryLimit\language.txt`.

Файлы PowerShell и Inno Setup должны быть в UTF-8 с BOM, потому что содержат кириллицу. Основной скрипт и `.iss` сохранены именно так.

## CI

Workflow `.github/workflows/build.yml` устанавливает Inno Setup на Windows-раннере, запускает тот же скрипт сборки и загружает установщик как артефакт. Он собирает версию **без** модуля Dell. Для публикации сборки с модулем добавьте его в контролируемой локальной сборке или в собственном шаге workflow, предварительно проверив условия Dell.

## Ручной чек-лист

- Запуск на русском и английском.
- Определение хотя бы на одном поддерживаемом ноутбуке.
- Проверка «Применить», «Снять ограничение», «Обновить».
- Переключение языка: приложение должно перезапуститься и сохранить выбор.
- Открытие «О программе» и окна поддержки на обоих языках.
- Установщик создаёт ярлыки и удаляет старые.
- Деинсталлятор удаляет файлы программы.

Отчёты о реальном оборудовании ASUS, Huawei/HONOR и Lenovo ThinkPad особенно полезны: эти backend в проекте на реальных моделях не проверялись.
