# Иконки интерфейса

[Lucide](https://lucide.dev) 0.460.0 (пакет `lucide-static`), лицензия ISC — `LICENSE.txt` рядом.
Один стиль у всех: сетка 24×24, линия 2 px, скруглённые концы.

Взяты только нужные. В файлах две правки, чтобы Godot их понимал:
- `stroke="currentColor"` → `stroke="#FFFFFF"`: Godot не знает `currentColor`, поэтому иконка
  белая, а цвет задаётся токеном (`modulate` / цвета иконок в теме);
- `width`/`height` 24 → 72: растр в 3× (чётко и на 2340×1080), в импорте включены мипмапы,
  чтобы уменьшенная иконка не рябила.

Новая иконка: скачать `https://unpkg.com/lucide-static@0.460.0/icons/<имя>.svg`, сделать
те же две правки, после импорта включить `mipmaps/generate=true` в её `.import`.

Сейчас есть: accessibility, bird, check, chevron-left, chevron-right, coffee, coins,
contrast, door-open, eye, hand, heart, house, info, layers, lightbulb, lock, map, music,
pause, pencil-ruler, play, rotate-ccw, settings, shirt, shopping-bag, sparkles, star, sun,
timer, trash-2, trophy, users, vibrate, volume-2, volume-x, x.
