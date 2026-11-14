# Экспорт под Linux/X11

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
