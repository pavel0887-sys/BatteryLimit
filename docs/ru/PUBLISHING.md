# Публикация на GitHub

[Назад к README](../../README.ru.md) · [English](../RELEASING.md)

Эта инструкция предполагает, что репозиторий будет `pavel0887-sys/BatteryLimit`, а версия релиза — `1.0`.

## 1. Подготовьте версию

Проверьте, что версия обновлена везде:

- `src/BatteryLimit.ps1`: `$script:AppVersion`;
- `installer/BatteryLimit-Setup.iss`: `MyAppVersion`, `VersionInfoVersion`, `VersionInfoProductVersion`;
- `README.md`, `README.ru.md` и документация;
- `CHANGELOG.md`.

Отдельно решите, будете ли выкладывать установщик с **Dell Command | PowerShell Provider**.

- Сборка из репозитория по умолчанию не включает модуль Dell.
- Это проприетарное ПО Dell. Включайте его только при наличии права на распространение.
- Если включаете, укажите это в описании релиза и сохраните лицензионные файлы модуля.

## 2. Проверьте и соберите

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1
```

Если модуль Dell сознательно включается:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File installer\build.ps1 -DellProviderPath "C:\path\to\DellBIOSProvider"
```

Результат: `dist\BatteryLimit-Setup-1.0.exe`. Контрольная сумма:

```powershell
Get-FileHash dist\BatteryLimit-Setup-1.0.exe -Algorithm SHA256
```

Проверьте на реальном оборудовании оба языка, «Применить», «Снять ограничение» и установщик.

## 3. Описание репозитория

Рекомендуемое описание GitHub:

```text
Battery charge limit utility for Windows laptops: Dell, ASUS, Huawei/HONOR, and Lenovo ThinkPad. Bilingual RU/EN interface.
```

Темы:

```text
battery, battery-health, charge-limit, dell, asus, huawei, lenovo, windows, powershell, inno-setup
```

## 4. Загрузите репозиторий

Первичная загрузка:

```powershell
git init
git add .
git commit -m "Battery Charge Limit 1.0"
git branch -M main
git remote add origin https://github.com/pavel0887-sys/BatteryLimit.git
git push -u origin main
```

Можно загрузить файлы и через веб-интерфейс GitHub, но через Git история сохраняется лучше.

## Если Git не установлен (загрузка через сайт)

Git для загрузки не обязателен. Можно использовать веб-интерфейс GitHub:

1. Создайте на GitHub новый **пустой** репозиторий (не добавляйте README, лицензию и `.gitignore`).
2. На странице быстрой настройки репозитория выберите **uploading an existing file**.
3. Перетащите в область загрузки содержимое папки репозитория. Папку `dist` загружать не нужно.
4. Подтвердите коммит.
5. Если веб-загрузчик пропустит скрытые файлы, добавьте `.gitignore`, `.gitattributes` и папку `.github` позже через **Add file**. Самому приложению они не нужны: это шаблоны issues и workflow сборки.
6. Создайте релиз по инструкции ниже.

Git можно установить позже с сайта <https://git-scm.com/download/win>, если понадобится история и удобные обновления. Для скачивания и использования приложения Git не нужен.

## 5. Создайте релиз

```powershell
git tag -a v1.0 -m "Battery Charge Limit 1.0"
git push origin v1.0
```

На GitHub:

1. Откройте **Releases → Draft a new release**.
2. Выберите тег `v1.0`.
3. Заголовок: `Battery Charge Limit 1.0`.
4. Вставьте текст релиза (см. [RELEASE_NOTES_1.0.md](RELEASE_NOTES_1.0.md)).
5. Прикрепите `BatteryLimit-Setup-1.0.exe`.
6. При желании добавьте SHA-256.
7. Опубликуйте релиз.

Вариант через GitHub CLI:

```powershell
gh release create v1.0 dist\BatteryLimit-Setup-1.0.exe `
  --title "Battery Charge Limit 1.0" `
  --notes-file docs\ru\RELEASE_NOTES_1.0.md
```

## 6. Чек-лист перед публикацией

- [ ] Версия обновлена везде.
- [ ] Обновлён `CHANGELOG.md`.
- [ ] `README.md` и `README.ru.md` показывают актуальную версию.
- [ ] Проверены русский и английский интерфейсы.
- [ ] Проверены «Применить», «Снять ограничение», «Обновить» на реальном ноутбуке.
- [ ] Проверено переключение языка и сохранение выбора.
- [ ] «О программе» и окно поддержки (включая кнопку GitHub) проверены на двух языках.
- [ ] Проверены выбор языка установщика и удаление старых ярлыков.
- [ ] Решение по модулю Dell отражено в описании релиза.
- [ ] Посчитан SHA-256 установщика.
- [ ] `dist\` не попадает в Git.
- [ ] В репозитории есть лицензия и уведомления о сторонних компонентах.

## 7. После релиза

- Закройте исправленные issues.
- Попросите отчёты о реальной проверке экспериментальных backend.
- Не называйте ASUS, Huawei или Lenovo проверенными, пока нет отчётов с реального оборудования.
- Обновляйте формулировку о лицензии Dell при изменении состава установщика.
