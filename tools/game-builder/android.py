"""Use the game's Android toolchain and verify the resulting APK."""

import json
import os
from pathlib import Path
import re
import shlex
import shutil
import tempfile
import zipfile

from builder import ABIS, BuildError, environment, path_at, publish, relative, tool

GRADLE_PROGRESS = re.compile(r"> Task :[A-Za-z0-9_:.-]+(?: (?:UP-TO-DATE|NO-SOURCE|FROM-CACHE|SKIPPED|FAILED))?"
                             r"|BUILD SUCCESSFUL in [0-9a-z ]+")


def tool_filename(name, batch=False):
    return name + ((".bat" if batch else ".exe") if os.name == "nt" else "")


def quoted(value):
    try:
        return json.loads(value)
    except (ValueError, TypeError):
        return ""


def godot_sections(path, preset):
    raw = path.read_text(encoding="utf-8-sig")
    sections = re.split(r"(?m)^\[([^\]\n]+)\][ \t]*$", raw)
    for index in range(1, len(sections), 2):
        name = sections[index]
        if not re.fullmatch(r"preset\.\d+", name):
            continue
        values = dict(re.findall(r"(?m)^(name|platform)=(.*)$", sections[index + 1]))
        if quoted(values.get("name")) == preset and quoted(values.get("platform")) == "Android":
            return sections, name
    raise BuildError("В export_presets.cfg отсутствует указанный пресет Android.")


def patch_godot(path, p, external_sign):
    sections, name = godot_sections(path, p["godot_preset"])
    options = name + ".options"
    if options not in sections[1::2]:
        sections.extend((options, "\n"))
    index = sections.index(options, 1) + 1
    values = {f"architectures/{abi}": "true" if abi in p["apk_abis"] else "false" for abi in ABIS}
    for field, key in (("apk_id", "package/unique_name"), ("apk_version", "version/name"), ("apk_code", "version/code")):
        if p[field]:
            values[key] = p[field] if field == "apk_code" else json.dumps(p[field], ensure_ascii=False)
    values["package/signed"] = "false" if external_sign else "true"
    for option in range(2, len(sections), 2):
        sections[option] = re.sub(r"(?m)^keystore/[^\r\n]*\n?", "", sections[option])
        if re.fullmatch(r"preset\.\d+", sections[option - 1]):
            # CLI export does not need Godot's device picker or adb polling.
            sections[option] = re.sub(r"(?m)^runnable\s*=\s*true[ \t]*$", "runnable=false", sections[option])
    for key, value in values.items():
        pattern = rf"(?m)^{re.escape(key)}=.*$"
        if re.search(pattern, sections[index]):
            sections[index] = re.sub(pattern, lambda _: f"{key}={value}", sections[index])
        else:
            sections[index] = sections[index].rstrip() + f"\n{key}={value}\n\n"
    path.write_text(sections[0] + "".join(f"[{sections[i]}]{sections[i+1]}"
                                         for i in range(1, len(sections), 2)), encoding="utf-8")


def enable_mobile_textures(project):
    path = project / "project.godot"
    raw = path.read_text(encoding="utf-8-sig")
    key = "textures/vram_compression/import_etc2_astc"
    pattern = rf"(?m)^{key}\s*=.*$"
    if re.search(pattern, raw):
        raw = re.sub(pattern, f"{key}=true", raw)
    elif re.search(r"(?m)^\[rendering\][ \t]*$", raw):
        raw = re.sub(r"(?m)^\[rendering\][ \t]*$", f"[rendering]\n{key}=true", raw)
    else:
        raw = raw.rstrip() + f"\n\n[rendering]\n\n{key}=true\n"
    path.write_text(raw, encoding="utf-8")


def godot_settings(executable, version):
    major_minor = ".".join(version.split(".")[:2])
    install = Path(executable).parent
    if any((install / marker).is_file() for marker in ("_sc_", "._sc_")):
        config = install / "editor_data"
        data = config
    elif os.name == "nt":
        config = Path(os.environ.get("APPDATA", Path.home() / "AppData/Roaming")) / "Godot"
        data = config
    else:
        config = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "godot"
        data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "godot"
    settings = config / f"editor_settings-{major_minor}.tres"
    values = {}
    if settings.is_file():
        for key, value in re.findall(r"(?m)^export/android/(android_sdk_path|java_sdk_path|debug_keystore)\s*=\s*(.*)$",
                                     settings.read_text(encoding="utf-8-sig")):
            values[key] = quoted(value)
    return values, data


def android_tools(sdk, java_home, runner):
    sdk = path_at(sdk, "Android SDK отсутствует", True)
    if not (sdk / "platforms").is_dir() or not any((folder / "android.jar").is_file()
                                                   for folder in (sdk / "platforms").iterdir()):
        raise BuildError("В Android SDK отсутствует платформа Android (android.jar). Установите её через SDK Manager.")
    build_tools = sdk / "build-tools"
    dirs = sorted((item for item in build_tools.iterdir() if item.is_dir()),
                  key=lambda item: tuple(map(int, re.findall(r"\d+", item.name))), reverse=True) if build_tools.is_dir() else []
    names = (tool_filename("aapt"), tool_filename("apksigner", True), tool_filename("zipalign"))
    for directory in dirs:
        paths = tuple(directory / name for name in names)
        if all(path.is_file() for path in paths):
            break
    else:
        raise BuildError("Установите Android SDK Build-Tools с aapt, apksigner и zipalign.")
    env = environment()
    if java_home:
        java = path_at(str(Path(java_home) / "bin" / tool_filename("java")), "Java в указанной папке JDK")
        env["JAVA_HOME"] = str(java.parent.parent)
    else:
        java = tool("java")
        if not java:
            raise BuildError("JDK не найден. Укажите папку JDK или добавьте Java в PATH.")
        env["JAVA_HOME"] = str(Path(java).resolve().parent.parent)
    path_at(str(Path(env["JAVA_HOME"]) / "bin" / tool_filename("javac")), "Для сборки требуется JDK с javac")
    env["PATH"] = str(Path(env["JAVA_HOME"]) / "bin") + os.pathsep + env.get("PATH", "")
    env["ANDROID_HOME"] = env["ANDROID_SDK_ROOT"] = str(sdk)
    runner.run([java, "-version"], "Хост · проверка JDK", quiet=True, timeout=15, env=env)
    aapt, apksigner, zipalign = paths
    signer_jar = apksigner.parent / "lib/apksigner.jar"
    signer = [java, "-jar", signer_jar] if signer_jar.is_file() else [apksigner]
    return sdk, (aapt, signer, zipalign), env


def apk_options(p, signing, runner):
    variant = p["apk_variant"]
    if variant not in ("debug", "release") or p["apk_mode"] not in ("godot", "gradle"):
        raise BuildError("Выберите Android-проект Gradle или пресет Godot и вариант debug/release.")
    if not p["apk_abis"] or set(p["apk_abis"]) - set(ABIS):
        raise BuildError("Выберите поддерживаемые Android ABI.")
    if p["apk_id"] and not re.fullmatch(r"[a-zA-Z][a-zA-Z0-9_]*(?:\.[a-zA-Z][a-zA-Z0-9_]*)+", p["apk_id"]):
        raise BuildError("Неверный Android package ID. Пример: org.example.game.")
    if p["apk_code"] and (not re.fullmatch(r"[1-9][0-9]{0,9}", p["apk_code"]) or int(p["apk_code"]) > 2100000000):
        raise BuildError("Version code должен быть целым числом от 1 до 2100000000.")
    if p["apk_version"] and not re.fullmatch(r"[0-9A-Za-z][0-9A-Za-z_.+\-]{0,79}", p["apk_version"]):
        raise BuildError("Версия APK должна иметь вид 1.0.0 или 1.0.0-beta.")
    root = path_at(p["apk_root"], "Для APK нужен Android-проект Gradle или проект Godot с Android-экспортом", True)
    sdk = p["apk_sdk"] or os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT", "")
    jdk = p["apk_jdk"] or os.environ.get("JAVA_HOME", "")
    if p["apk_mode"] == "godot":
        if not (root / "project.godot").is_file() or not (root / "export_presets.cfg").is_file():
            raise BuildError("Для APK нужны project.godot и настроенный export_presets.cfg. Windows/Linux-бинарник не подходит.")
        sections, name = godot_sections(root / "export_presets.cfg", p["godot_preset"])
        exe = tool(p["godot"] or "godot")
        if not exe:
            raise BuildError("Укажите исполняемый файл Godot с поддержкой headless.")
        release = runner.run([exe, "--version"], "Хост · проверка Godot", quiet=True, timeout=20).strip()
        version = re.search(r"\b4\.\d+\.\d+\.[\w-]+", release)
        if not version:
            raise BuildError("Поддерживаются Android-пресеты Godot 4.")
        settings, data = godot_settings(exe, version.group())
        for field, config in (("apk_sdk", "android_sdk_path"), ("apk_jdk", "java_sdk_path")):
            value = settings.get(config, "")
            if not value or (p[field] and Path(p[field]).resolve() != Path(value).resolve()):
                raise BuildError("Укажите тот же SDK/JDK в настройках Godot → Export → Android и в профиле сборщика.")
        sdk = settings["android_sdk_path"]
        jdk = settings["java_sdk_path"]
        sdk_path = path_at(sdk, "Android SDK отсутствует", True)
        path_at(str(sdk_path / "platform-tools" / tool_filename("adb")),
                "В Android SDK для Godot отсутствует Platform-Tools (adb)")
        if variant == "debug":
            path_at(settings.get("debug_keystore", ""), "Укажите debug keystore в настройках Android редактора Godot")
        option_name = name + ".options"
        options = (sections[sections.index(option_name, 1) + 1] if option_name in sections[1::2] else "")
        template = re.search(rf"(?m)^custom_template/{variant}=(.+)$", options)
        template = quoted(template[1]) if template else ""
        uses_gradle = bool(re.search(r"(?m)^gradle_build/use_gradle_build=true\s*$", options))
        if template:
            path_at(str(root / template.removeprefix("res://")), "Пользовательский Android-шаблон Godot")
        elif uses_gradle:
            custom_source = re.search(r"(?m)^gradle_build/android_source_template=(.+)$", options)
            custom_source = quoted(custom_source[1]) if custom_source else ""
            custom_folder = re.search(r"(?m)^gradle_build/gradle_build_directory=(.+)$", options)
            location = quoted(custom_folder[1]) if custom_folder else ""
            build_directory = root / (location.removeprefix("res://") if location else "android/build")
            if not (build_directory / "gradlew").is_file():
                if custom_source:
                    path_at(str(root / custom_source.removeprefix("res://")), "Исходный Android-шаблон Godot")
                else:
                    path_at(str(data / "export_templates" / version.group() / "android_source.zip"),
                            f"Исходный Android-шаблон Godot {version.group()}")
                raise BuildError("Установите шаблон Android Build Template в редакторе Godot для этого проекта.")
        else:
            path_at(str(data / "export_templates" / version.group() / f"android_{variant}.apk"),
                    f"Шаблон Android для Godot {version.group()}")
        if variant == "release" and not signing.get("keystore"):
            raise BuildError("Для release-экспорта Godot укажите keystore, alias и пароли на вкладке подписи.")
    else:
        exe = root / ("gradlew.bat" if os.name == "nt" else "gradlew")
        if not exe.is_file() or not any((root / filename).is_file() for filename in ("settings.gradle", "settings.gradle.kts")):
            raise BuildError("Для APK нужен Android-проект с Gradle Wrapper и settings.gradle(.kts). Windows/Linux-бинарник не подходит.")
        wrapper = root / "gradle/wrapper"
        for filename in ("gradle-wrapper.jar", "gradle-wrapper.properties"):
            path_at(str(wrapper / filename), f"Файл Gradle Wrapper {filename}")
        if p["gradle_module"] not in ("", ":") and not re.fullmatch(
            r"[A-Za-z0-9_-]+(?::[A-Za-z0-9_-]+)*", p["gradle_module"]
        ):
            raise BuildError("Укажите путь Gradle-модуля, например app или games:demo.")
        if p["gradle_apk"]:
            relative(p["gradle_apk"], "Путь результата Gradle")
        if any(p[item] for item in ("apk_id", "apk_version", "apk_code")) and not p["gradle_override"]:
            raise BuildError("Для переопределения ID или версии Gradle проект должен поддерживать свойства сборщика.")
    if signing.get("keystore"):
        path_at(signing["keystore"], "Android keystore")
        if not all(signing.get(key) for key in ("alias", "store_password", "key_password")):
            raise BuildError("Для подписи APK укажите alias, пароль keystore и пароль ключа.")
    sdk, tools, env = android_tools(sdk, jdk, runner)
    return root, exe, tools, env


def gradle_output(p, root, exe, env, runner):
    module = p["gradle_module"].strip(":")
    variant = p["apk_variant"]
    task = f":{module + ':' if module else ''}assemble{variant.capitalize()}"
    module_path = root.joinpath(*module.split(":"))
    custom = p["gradle_apk"]
    output_dir = module_path / "build/outputs/apk" / variant
    def candidates():
        return [path for path in ([root / custom] if custom else sorted(output_dir.glob("*.apk"))) if path.is_file()]

    def stamp(path):
        stat = path.stat()
        return stat.st_mtime_ns, stat.st_ctime_ns, stat.st_size

    previous = {path: stamp(path) for path in candidates()}
    args = [str(exe.name) if os.name == "nt" else str(exe), task, "--no-daemon", "--console=plain", "--rerun-tasks"]
    if p["gradle_override"]:
        args.append("-PgameBuilderAbis=" + ",".join(p["apk_abis"]))
        for field, name in (("apk_id", "PackageId"), ("apk_version", "VersionName"), ("apk_code", "VersionCode")):
            if p[field]:
                args.append(f"-PgameBuilder{name}={p[field]}")
    if os.name == "nt":
        args = ["cmd.exe", "/d", "/c", *args]
    else:
        args.insert(0, "bash")
    runner.run(args, f"Хост · Gradle {task}",
               cwd=root, env=env, quiet=True, visible_output=GRADLE_PROGRESS, timeout=1800)
    apks = [path for path in candidates() if path not in previous or stamp(path) != previous[path]]
    if len(apks) != 1:
        raise BuildError("Gradle должен создать или обновить один APK. Проверьте путь результата и вариант сборки.")
    return apks[0]


def build_apk(p, signing, runner, verify_only=False):
    root, exe, tools, env = apk_options(p, signing, runner)
    if verify_only:
        return None
    aapt, apksigner, zipalign = tools
    variant = p["apk_variant"]
    with tempfile.TemporaryDirectory(prefix="game-apk-") as folder:
        temp = Path(folder)
        out = temp / "original.apk"
        env["TEMP"] = env["TMP"] = env["TMPDIR"] = str(temp)
        if p["apk_mode"] == "godot":
            staged = temp / "game"
            shutil.copytree(root, staged, ignore=shutil.ignore_patterns(
                ".git", ".godot", ".gradle", "*.keystore", "*.jks", "*.p12", "*.pfx"))
            patch_godot(staged / "export_presets.cfg", p, bool(signing.get("keystore")))
            enable_mobile_textures(staged)
            base = [exe, "--headless", "--path", staged]
            runner.run([*base, "--import"],
                       "Хост · Godot импортирует ресурсы", env=env, timeout=300)
            try:
                runner.run([*base, f"--export-{variant}", p["godot_preset"], out],
                           f"Хост · Godot экспортирует APK {variant}", env=env, quiet=True, timeout=1200)
            except BuildError as exc:
                raise BuildError(f"{exc} Проверьте экспорт этого пресета в редакторе Godot.") from exc
        else:
            source = gradle_output(p, root, exe, env, runner)
            shutil.copyfile(source, out)
        if not out.is_file() or not zipfile.is_zipfile(out):
            raise BuildError("Инструмент не создал читаемый APK. Проверьте настройки Android-проекта или пресета.")
        if signing.get("keystore"):
            aligned = temp / "aligned.apk"
            signed = temp / "signed.apk"
            runner.run([zipalign, "-P", "16", "-f", "4", out, aligned], "Хост · выравнивание APK", env=env, quiet=True)
            secret_env = {**env, "GB_STORE_PASSWORD": signing["store_password"], "GB_KEY_PASSWORD": signing["key_password"]}
            runner.run([*apksigner, "sign", "--ks", Path(signing["keystore"]).resolve(), "--ks-key-alias", signing["alias"],
                        "--ks-pass", "env:GB_STORE_PASSWORD", "--key-pass", "env:GB_KEY_PASSWORD",
                        "--out", signed, aligned],
                       "Хост · подпись APK (проверьте keystore, alias и пароли при ошибке)", env=secret_env, quiet=True)
            out = signed
        info = runner.run([aapt, "dump", "badging", out], "Хост · проверка метаданных APK", env=env, quiet=True)
        match = re.search(r"(?m)^package: name='([^']+)' versionCode='([^']+)' versionName='([^']*)'", info)
        if not match:
            raise BuildError("В APK отсутствуют метаданные AndroidManifest.xml.")
        package, code, version = match.groups()
        for key, actual in (("apk_id", package), ("apk_code", code), ("apk_version", version)):
            if p[key] and p[key] != actual:
                raise BuildError(f"Проект не применил значение {key}. В APK получено: {actual}.")
        with zipfile.ZipFile(out) as archive:
            native = sorted({part[1] for name in archive.namelist()
                             if len(part := name.split("/")) >= 3 and part[0] == "lib" and name.endswith(".so")})
        if (native or p["apk_mode"] == "godot") and set(native) != set(p["apk_abis"]):
            raise BuildError(f"ABI в APK: {', '.join(native) or 'отсутствуют'}. Проверьте abiFilters/экспорт проекта.")
        try:
            verified = runner.run([*apksigner, "verify", "--verbose", "--print-certs", out],
                                  "Хост · проверка подписи APK", env=env, quiet=True)
        except BuildError as exc:
            raise BuildError("Подпись APK не прошла проверку. Настройте подпись проекта или укажите keystore.") from exc
        runner.log(f"APK · {package} · {version} (код {code}) · ABI: {', '.join(native) or 'универсальный (без .so)'}")
        for line in verified.splitlines():
            if "certificate SHA-256 digest:" in line or re.match(r"Verified using v[1-4] scheme", line):
                runner.log(line)
        stem = re.sub(r"[^A-Za-z0-9_.+-]", "_", f"{package}-{version}-{variant}")
        filename = temp / (stem + ".apk")
        out.replace(filename)
        runner.check()
        return publish(filename, Path(p["output"]))
