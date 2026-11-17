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
