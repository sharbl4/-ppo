# Сборка RPM для Авроры

GitVerse собирает `ru.shertwg.escapefromomsk` версии `0.1.7` для ARMv7 (armv7hl). Запустите
`Aurora OS ARMv7 RPM` вручную в CI/CD или отправьте ветку `aurora-armv7` в GitVerse.
При успешной сборке в запуске появится артефакт `aurora-armv7-rpm`.

Файлы из архива нужно положить рядом с `project.godot`. У проекта должны быть
четыре иконки `86.png`, `108.png`, `128.png`, `172.png` в
`assets/ui/branding/aurora/` или `icons/`. Экспортёр использует временный пресет
с мобильной меткой, ETC2/ASTC и включением JSON-ресурсов.

Скрипт использует публичную тестовую подпись Regular из SDK. Если в проекте
уже есть публичная пара ОМП, положите её в
`certs/regular_key.pem` и `certs/regular_cert.pem`. На ОС Аврора 5 для
установки такой сборки нужен режим разработчика. Для проверки цепочки
доверия в CI положите корневой сертификат ОМП в `certs/rootcacert-omp.pem`
или используйте его копию из SDK в `/etc/keys/packages/ca.pem`.

Сборка основана на [примере ПМиФИ ОмГТУ](https://gitverse.ru/pmifi/godot-aurora-build-ci-cd)
и [SDK Aurora Build Tools](https://developer.auroraos.ru/doc/sdk/tools/apptool).
