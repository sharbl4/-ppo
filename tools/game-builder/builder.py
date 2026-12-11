"""Profiles, tool execution and Aurora RPM packaging."""

import json
import os
from pathlib import Path, PurePosixPath
import queue
import re
import shutil
import signal
import subprocess
import tempfile
import threading
import time
import uuid

HERE = Path(__file__).resolve().parent
MATRIX = json.loads((HERE / "matrix.json").read_text(encoding="utf-8"))
ABIS = ("armeabi-v7a", "arm64-v8a", "x86", "x86_64")
DOCKER_URL = "https://www.docker.com/products/docker-desktop/"
DEFAULT = {
    "name": "", "package": "", "version": "1.0.0", "output": "dist",
    "rpm_enabled": True, "apk_enabled": False,
    "rpm_system": f"{MATRIX['system']} / SDK {MATRIX['sdk']}",
    "rpm_arches": list(MATRIX["targets"]), "rpm_mode": "ready", "rpm_root": "",
    "rpm_arch_dir": "", "rpm_exe": "", "rpm_files": "", "rpm_icons": "",
    "rpm_command": "", "rpm_spec": "", "rpm_license": "LicenseRef-Project",
    "rpm_release": "1", "rpm_requires": "", "rpm_permissions": "",
    "rpm_arguments": "", "rpm_common": False,
    "apk_mode": "godot", "apk_root": "", "apk_variant": "debug",
    "apk_abis": ["arm64-v8a"], "apk_id": "", "apk_version": "", "apk_code": "",
    "apk_sdk": "", "apk_jdk": "", "godot": "", "godot_preset": "Android",
    "gradle_module": "app", "gradle_apk": "", "gradle_override": False,
}
PATH_FIELDS = ("output", "rpm_root", "rpm_icons", "rpm_spec", "apk_root", "apk_sdk", "apk_jdk")
PACKAGE = re.compile(r"[a-z][a-z0-9]*(?:\.[a-z][a-z0-9_-]*){2,}")


class BuildError(Exception):
    pass


class NoDocker(BuildError):
    pass


class Cancelled(Exception):
    pass


def profile(data, base=None):
    if not isinstance(data, dict) or type(data.get("schema", 1)) is not int or data.get("schema", 1) != 1:
        raise BuildError("Ожидается JSON-профиль версии 1.")
    result = {}
    for key, default in DEFAULT.items():
        value = data.get(key, default)
        if type(value) is not type(default) or (
            isinstance(value, list) and any(not isinstance(item, str) for item in value)
        ):
            raise BuildError(f"Неверный тип значения в поле {key}.")
        result[key] = value
    if base:
        for key in PATH_FIELDS + ("godot",):
            value = result[key]
            if value and (key != "godot" or any(sep in value for sep in ("/", "\\"))):
                result[key] = str((base / Path(value).expanduser()).resolve())
    return result


def load_profile(path):
    return profile(json.loads(path.read_text(encoding="utf-8-sig")), path.resolve().parent)


def save_profile(path, values):
    data = profile(values)
    for key in PATH_FIELDS + ("godot",):
        value = data[key]
        if value and (key != "godot" or any(sep in value for sep in ("/", "\\"))):
            absolute = Path(value).expanduser().resolve()
            try:
                data[key] = os.path.relpath(absolute, path.resolve().parent)
            except ValueError:
                data[key] = str(absolute)
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", encoding="utf-8", delete=False) as temp:
        temporary = Path(temp.name)
        json.dump({"schema": 1, **data}, temp, ensure_ascii=False, indent=2)
        temp.write("\n")
    try:
        temporary.replace(path)
    finally:
        temporary.unlink(missing_ok=True)


def path_at(value, label, directory=False):
    path = Path(value).expanduser()
    if not value or not (path.is_dir() if directory else path.is_file()):
        raise BuildError(f"{label}. Укажите существующий путь.")
    return path.resolve()


def relative(value, label, *, optional=False):
    if not value and optional:
        return ""
    path = PurePosixPath(value.replace("\\", "/"))
    if not value or not path.parts or path.is_absolute() or ".." in path.parts or re.search(r"[:\r\n\t\x00]", value):
        raise BuildError(f"{label}. Нужен относительный путь внутри проекта.")
    return path.as_posix()


def files_list(text):
    result = []
    for line in text.splitlines():
        if not line.strip():
            continue
        source, sep, destination = line.partition("=>")
        source = relative(source.strip(), "Ресурсы")
        destination = relative(destination.strip(), "Путь установки") if sep else source
        if any(PurePosixPath(previous) == PurePosixPath(destination) or
               PurePosixPath(previous) in PurePosixPath(destination).parents or
               PurePosixPath(destination) in PurePosixPath(previous).parents for _, previous in result):
            raise BuildError(f"Пути установки пересекаются: {destination}")
        result.append((source, destination))
    return result


def tool(name):
    found = shutil.which(name)
    if found:
        return found
    if name == "docker" and os.name == "nt":
        candidate = Path(os.environ.get("ProgramFiles", "C:/Program Files")) / "Docker/Docker/resources/bin/docker.exe"
        if candidate.is_file():
            return str(candidate)
    return None


def environment():
    # Avoid forwarding Android signing overrides or global JVM injection to tools.
    blocked = ("GODOT_ANDROID_KEYSTORE", "ORG_GRADLE_PROJECT_", "GB_")
    return {key: value for key, value in os.environ.items()
            if not key.upper().startswith(tuple(item.upper() for item in blocked))
            and key.upper() not in {"JAVA_TOOL_OPTIONS", "_JAVA_OPTIONS", "JDK_JAVA_OPTIONS"}}


class Runner:
    def __init__(self, log, cancelled):
        self.log = log
        self.cancelled = cancelled

    def check(self):
        if self.cancelled.is_set():
            raise Cancelled()

    def run(self, args, stage, *, cwd=None, env=None, quiet=False, timeout=None,
            container=None, visible_output=None):
        self.check()
        self.log(stage)
        flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
        options = {"creationflags": flags} if os.name == "nt" else {"start_new_session": True}
        try:
            proc = subprocess.Popen(
                [str(arg) for arg in args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                stdin=subprocess.DEVNULL, cwd=cwd, env=env if env is not None else environment(),
                **options,
            )
        except OSError as exc:
            raise BuildError(f"{stage}. Не удалось запустить инструмент ({exc.strerror}).") from exc

        lines = queue.Queue()

        def read_output():
            with proc.stdout:
                for line in proc.stdout:
                    lines.put(line.decode("utf-8", errors="replace").rstrip())
            lines.put(None)

        threading.Thread(target=read_output, daemon=True).start()
        captured = []
        started = time.monotonic()
        try:
            while True:
                self.check()
                if timeout and time.monotonic() - started > timeout:
                    raise BuildError(f"{stage}. Истекло время ожидания.")
                try:
                    line = lines.get(timeout=0.1)
                except queue.Empty:
                    continue
                if line is None:
                    break
                if not quiet or (visible_output and visible_output.fullmatch(line)):
                    self.log(line)
                if len(captured) < 2000:
                    captured.append(line)
            while proc.poll() is None:
                self.check()
                if timeout and time.monotonic() - started > timeout:
                    raise BuildError(f"{stage}. Истекло время ожидания.")
                time.sleep(0.1)
        except (Cancelled, BuildError):
            if container:
                try:
                    subprocess.run([args[0], "rm", "-f", container], capture_output=True,
                                   timeout=8, creationflags=flags, check=False)
                except (OSError, subprocess.TimeoutExpired):
                    self.log("Docker не подтвердил остановку контейнера.")
            if proc.poll() is None:
                if os.name == "nt":
                    try:
                        subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"],
                                       capture_output=True, timeout=8, creationflags=flags, check=False)
                    except (OSError, subprocess.TimeoutExpired):
                        self.log("Windows не подтвердила остановку дочерних процессов.")
                else:
                    try:
                        os.killpg(proc.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                if proc.poll() is None:
                    proc.kill()
                proc.wait(timeout=10)
            raise
        if proc.returncode:
            raise BuildError(f"{stage}. Код завершения {proc.returncode}.")
        return "\n".join(captured)


def docker_check(runner):
    docker = tool("docker")
    if not docker:
        raise NoDocker("Docker не найден. Открываю официальную страницу загрузки Docker Desktop.")
    try:
        answer = runner.run([docker, "info", "--format", "{{.OSType}}"],
                            "Хост · проверка Docker", quiet=True, timeout=15)
    except BuildError as exc:
        raise BuildError("Docker установлен, но служба недоступна. Запустите Docker Desktop и проверьте docker info.") from exc
    if answer.strip() != "linux":
        raise BuildError("Переключите Docker Desktop на Linux containers.")
    return docker


def rpm_options(p, arch):
    if p["rpm_system"] != DEFAULT["rpm_system"] or arch not in MATRIX["targets"]:
        raise BuildError("Выберите цель из матрицы Авроры.")
    if not PACKAGE.fullmatch(p["package"]):
        raise BuildError("ID RPM должен иметь вид org.example.game (строчные латинские буквы).")
    if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", p["version"]):
        raise BuildError("Версия RPM должна иметь вид 1.0.0.")
    if not re.fullmatch(r"[1-9][0-9]*", p["rpm_release"]):
        raise BuildError("Номер выпуска RPM должен быть целым положительным числом.")
    if p["rpm_mode"] not in ("ready", "source", "godot") or (p["rpm_mode"] == "source" and not p["rpm_command"].strip()):
        raise BuildError("Выберите готовые файлы, проект Godot или введите команду сборки Bash.")
    for label, value in (("Имя", p["name"]), ("Лицензия", p["rpm_license"]),
                         ("Зависимости", p["rpm_requires"]), ("Права", p["rpm_permissions"]),
                         ("Аргументы запуска", p["rpm_arguments"])):
        if any(char in value for char in "\r\n\x00%") or (label in {"Имя", "Лицензия"} and not value.strip()):
            raise BuildError(f"Поле «{label}» содержит недопустимые символы или пустое.")
    root = path_at(p["rpm_root"], "Папка RPM", True)
    archdir = relative(p["rpm_arch_dir"].replace("{arch}", arch), "Подпапка архитектуры", optional=True)
    if archdir and p["rpm_mode"] == "ready":
        root = path_at(str(root / archdir), f"Папка сборки {arch}", True)
    exe = "" if p["rpm_mode"] == "godot" else relative(p["rpm_exe"].replace("{arch}", arch), "Исполняемый файл")
    mappings = files_list(p["rpm_files"].replace("{arch}", arch))
    common = p["rpm_common"] or p["rpm_mode"] == "godot"
    for _, destination in mappings:
        top = PurePosixPath(destination).parts[0]
        if (common and top in {"lib", "licenses"}) or (p["rpm_mode"] == "godot" and top == "resources.pck"):
            raise BuildError(f"Путь {destination} зарезервирован для файлов сборщика.")
    icons = path_at(p["rpm_icons"], "Папка иконок RPM", True)
    for size in MATRIX["icon_sizes"]:
        png = path_at(str(icons / f"{size}.png"), f"Иконка {size}.png")
        with png.open("rb") as file:
            header = file.read(24)
        if (header[:8] != b"\x89PNG\r\n\x1a\n" or
            tuple(int.from_bytes(header[i:i+4], "big") for i in (16, 20)) != (size, size)):
            raise BuildError(f"Иконка {size}.png должна быть PNG {size}×{size}.")
    spec = path_at(p["rpm_spec"], "Spec-файл") if p["rpm_spec"] else HERE / "aurora/game.spec.in"
    if p["rpm_mode"] == "godot" and not (root / "project.godot").is_file():
        raise BuildError("Укажите папку проекта с project.godot для Godot 4.4.1.")
    if p["rpm_mode"] == "ready":
        binary = path_at(str(root / exe), "Исполняемый файл RPM")
        with binary.open("rb") as handle:
            header = handle.read(20)
        _, _, _, machine, elf_class = MATRIX["targets"][arch]
        if header[:6] != b"\x7fELF" + bytes([elf_class, 1]) or int.from_bytes(header[18:20], "little") != machine:
            raise BuildError(f"Файл {exe} должен быть ELF для {arch}.")
        for src, _ in mappings:
            if not (root / src).exists():
                raise BuildError(f"Ресурс отсутствует: {root / src}")
    return root, exe, mappings, icons, spec


def publish(source, directory):
    directory.mkdir(parents=True, exist_ok=True)
    destination = directory / source.name
    with tempfile.NamedTemporaryFile(dir=directory, delete=False) as temp:
        temporary = Path(temp.name)
        try:
            with source.open("rb") as file:
                shutil.copyfileobj(file, temp)
        except BaseException:
            temp.close()
            temporary.unlink(missing_ok=True)
            raise
    try:
        temporary.replace(destination)
    finally:
        temporary.unlink(missing_ok=True)
    return destination


def build_rpm(p, arch, runner, verify_only=False, signing=None):
    docker = docker_check(runner)
    root, exe, mappings, icons, spec = rpm_options(p, arch)
    signing = signing or {}
    key, cert, ca = (signing.get(field, "") for field in ("rpm_key", "rpm_cert", "rpm_ca"))
    if bool(key) != bool(cert) or (ca and not key):
        raise BuildError("Для RPM укажите пару ключ/сертификат Regular. Корневой сертификат можно указать вместе с парой.")
    certificates = []
    for value, name, label in ((key, "regular_key.pem", "Закрытый ключ Regular"),
                               (cert, "regular_cert.pem", "Сертификат Regular"),
                               (ca, "rootcacert-omp.pem", "Корневой сертификат Авроры")):
        if value:
            certificates.append((path_at(value, label), name))
    if verify_only:
        try:
            runner.run([docker, "image", "inspect", MATRIX["image"]], "Docker · проверка образа SDK",
                       quiet=True, timeout=15)
        except BuildError:
            runner.log("Образ SDK отсутствует локально. Docker загрузит его при первой сборке.")
        return None
    with tempfile.TemporaryDirectory(prefix="game-rpm-") as folder:
        workspace = Path(folder)
        config = workspace / "config"
        out = workspace / "output"
        config.mkdir()
        out.mkdir()
        for size in MATRIX["icon_sizes"]:
            shutil.copyfile(icons / f"{size}.png", config / f"{size}.png")
        for source, name in certificates:
            shutil.copyfile(source, config / name)
        def put(name, data):
            (config / name).write_text(data, encoding="utf-8", newline="\n")

        put("files.tsv", "".join(f"{src}\t{dest}\n" for src, dest in mappings))
        put("build.sh", p["rpm_command"].replace("\r\n", "\n"))
        put("package.sh", (HERE / "aurora/package.sh").read_text(encoding="utf-8"))
        put("godot.sh", (HERE / "aurora/godot.sh").read_text(encoding="utf-8"))
        package = p["package"]
        org, app = package.rsplit(".", 1)
        godot_mode = p["rpm_mode"] == "godot"
        common = p["rpm_common"] or godot_mode
        args = p["rpm_arguments"] or ("--main-pack {data}/resources.pck" if godot_mode else "")
        args = args.replace("{data}", f"/usr/share/{package}")
        put(f"{package}.desktop", f"""[Desktop Entry]
Type=Application
Name={p['name'].strip().replace(chr(92), chr(92) * 2)}
Icon={package}
Exec=/usr/bin/{package}{' ' + args if args else ''}
X-Nemo-Application-Type=no-invoker
Categories=Game;

[X-Application]
OrganizationName={org}
ApplicationName={app}
Permissions={p['rpm_permissions']}
""")
        variables = {
            "PACKAGE": package, "VERSION": p["version"], "RELEASE": p["rpm_release"],
            "LICENSE": p["rpm_license"], "SUMMARY": p["name"].strip(),
            "REQUIRES": f"Requires: {p['rpm_requires']}" if p["rpm_requires"] else "",
            "EXCLUDES": ("%global __requires_exclude ^lib(freetype|xkbcommon)[.]so[.].*$\n"
                         "%global __provides_exclude_from ^%{_datadir}/%{name}/lib/.*$") if common else "",
        }
        put("package.spec", re.sub(r"@([A-Z]+)@", lambda match: variables.get(match[1], match[0]),
                                   spec.read_text(encoding="utf-8-sig")))
        target, sysroot, libdir, machine, elf_class = MATRIX["targets"][arch]
        container = f"game-builder-{uuid.uuid4().hex}"
        docker_args = [docker, "run", "--rm", "--name", container, "--platform", "linux/amd64"]
        user = "1000:1000" if os.name == "nt" else f"{os.getuid()}:{os.getgid()}"
        docker_args.extend(["--user", user])
        for source, mount in ((root, "/source:ro"), (config, "/config:ro"), (out, "/output")):
            docker_args.extend(["--volume", f"{source}:{mount}"])
        docker_args.extend(["--entrypoint", "/bin/bash", MATRIX["image"], "/config/package.sh",
                            arch, target, sysroot, libdir, machine, elf_class, package, p["version"],
                            p["rpm_release"], p["rpm_mode"], exe, "yes" if common else "no",
                            p["rpm_arch_dir"].replace("{arch}", arch).replace("\\", "/")
                            if p["rpm_mode"] == "source" else ""])
        runner.run(docker_args, f"Docker · SDK {MATRIX['sdk']} · RPM {arch}", container=container)
        runner.check()
        return publish(out / f"{package}-{p['version']}-{p['rpm_release']}.{arch}.rpm", Path(p["output"]))
