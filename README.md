# Попытайся покинуть Омск · 1.1.1

В 1.1.1 уменьшены карточки магазина, исправлено перекрытие превью JVCR и добавлены кнопки соцсетей в магазине и титрах.

| Пакет | Устройство |
| --- | --- |
| `try_to_leave_omsk-1.1.1.apk` | Android 5.0 и новее, ARM и x86, 32 и 64 бита |
| `try_to_leave_omsk-1.1.1-16k.apk` | Android 7.0 и новее, ARM64 и x86-64, с поддержкой страниц памяти 16 КБ |
| `ru.shertwg.escapefromomsk-1.1.1-1.armv7hl.rpm` | ОС Аврора 5 с 32-битным окружением, включая F+ Pro R570E и T1100 |
| `ru.shertwg.escapefromomsk-1.1.1-1.aarch64.rpm` | 64-битная ОС Аврора 5 на ARM |
| `ru.shertwg.escapefromomsk-1.1.1-1.x86_64.rpm` | Эмулятор ОС Аврора 5 |

Оба APK подписаны тем же тестовым ключом, что и версия 1.0.0. Для RPM с публичной подписью Regular включите режим разработчика на Авроре 5.

Контрольные суммы опубликованы в [SHA256SUMS.txt](SHA256SUMS.txt). Установите Git LFS, чтобы скачать пакеты через Git.

```sh
git lfs install
git clone --branch release-assets/1.1.1 --single-branch git@gitverse.ru:studentlabs/2026_autumn_shertwg.git omsk-1.1.1
```

[Исходный код версии 1.1.1](https://gitverse.ru/studentlabs/2026_autumn_shertwg/tree/v1.1.1)
