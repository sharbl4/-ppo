# Экспорт игры

## Android: тестовый APK

1. Установите **OpenJDK 17** и **Android SDK**. Через SDK Manager добавьте **Android SDK Platform 34**, **Build-Tools 34.0.0**, **Platform-Tools** и **Command-line Tools**. Полный список компонентов, в том числе для сборки Gradle, есть в [инструкции Godot 4.4](https://docs.godotengine.org/en/4.4/tutorials/export/exporting_for_android.html).
2. В Godot 4.4.1 откройте **Редактор → Управление шаблонами экспорта** и установите шаблоны **4.4.1.stable**.
3. В **Редактор → Настройки редактора → Export → Android** укажите **Java SDK Path** (папку JDK 17) и **Android SDK Path** (обычно `%LOCALAPPDATA%\Android\Sdk` на Windows).
4. Откройте **Проект → Экспорт → Android → Экспортировать проект**. Выберите файл `try_to_leave_omsk.apk` и оставьте включённым **Экспорт с отладкой** для тестовой установки. Пресет использует готовый шаблон Godot и включает обе архитектуры ARM.

Из PowerShell, в корне проекта (замените путь к Godot на свой):

```powershell
$godot = 'C:\Godot\Godot_v4.4.1-stable_win64_console.exe'
New-Item -ItemType Directory -Force build/android | Out-Null
& $godot --headless --export-debug "Android" build/android/try_to_leave_omsk.apk
```

Готовый APK можно открыть на Android или установить командой `adb install -r build/android/try_to_leave_omsk.apk` на подключённое устройство с отладкой по USB. Для обновления с сохранением данных сохраняйте идентификатор приложения и используйте тот же ключ подписи.

APK предназначен для Android. Для нативной установки на ОС Аврора требуется [подписанный RPM](https://developer.auroraos.ru/doc/software_development/guidelines/rpm_requirements).

## ОС Аврора: подписанный RPM для ARM64

Пресет `AuroraOS ARM64` предназначен для устройств `aarch64`. Имя пакета — `ru.shertwg.escapefromomsk`, версия соответствует Android-пресету. Для `armv7hl` нужен соответствующий шаблон и отдельная сборка.

1. Откройте проект в [Godot 4.4.1 для Авроры](https://github.com/savegame/godot/releases/tag/4.4.1-auroraos-4). В настройках редактора в разделе `Export → AuroraOS` задайте путь к Aurora SDK **MB2** и к ARM64-шаблону того же релиза, что и редактор. Прямой экспорт из Godot использует `sfdk engine exec` и цели `sb2`, поэтому ему нужен запущенный Build Engine с целью `aarch64`.
2. В пресете `AuroraOS ARM64` укажите сертификат и ключ в разделе `Sign`. Для тестовой установки подходят публичные файлы `regular_cert.pem` и `regular_key.pem` из [документации Авроры](https://developer.auroraos.ru/doc/sdk/app_development/packaging/package_signing). Пути к локальным ключам и пароли не включайте в коммит.
3. Экспортируйте релиз в `build/aurora/` внутри рабочего каталога Aurora SDK. На Авроре 5 для установки с публичной подписью Regular включите режим разработчика.

Проверка в сборочном окружении Авроры. Подставьте имя полученного файла и корневой сертификат доверия:

```sh
rpm-validator -p regular "$rpm"
rpmsign-external verify --root-cert "$root_cert" "$rpm"
```

## Linux/X11

Пресет лежит в `export_presets.cfg` и называется `Linux/X11`.

- Платформа: `Linux/X11`
- Путь экспорта: `build/linux/try_to_leave_omsk.x86_64`
- Фильтр ресурсов: все ресурсы проекта
- Дополнительный фильтр файлов: `*.json` — чтобы JSON-уровни попали в сборку
- Поля для ОС Аврора не добавлены: они появятся только после подтверждения порта Godot и SDK

Папка `build/` добавлена в `.gitignore`, поэтому собранные файлы не попадают в коммит.

Для экспорта нужны шаблоны Godot 4.4.1 для Linux/X11. Команда из папки проекта:

```powershell
$env:GODOT = "D:\Godot\Godot_v4.4.1-stable_win64_console.exe"
& $env:GODOT --headless --export-release "Linux/X11" build/linux/try_to_leave_omsk.x86_64
```

Проверить пресет можно и без шаблонов: `export_presets.cfg` должен открываться редактором без ошибок, а `include_filter` должен содержать `*.json`.
