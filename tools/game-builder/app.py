"""Russian desktop interface for game packaging."""

import os
from pathlib import Path
import queue
import subprocess
import threading
import tkinter as tk
from tkinter import filedialog, messagebox, ttk
import webbrowser

from android import build_apk
from builder import (
    ABIS, DEFAULT, DOCKER_URL, MATRIX, BuildError, Cancelled, NoDocker, Runner,
    build_rpm, docker_check, load_profile, profile, save_profile,
)


class BuilderApp:
    def __init__(self, root):
        self.root = root
        self.events = queue.Queue()
        self.running = False
        self.cancel = threading.Event()
        self.filename = None
        self.failed = []
        self.retry = None
        self.vars = {}
        self.groups = {}
        self.signing = {}
        self.actions = []
        self.opened_download = False
        root.title("Сборщик игровых пакетов")
        width = min(1120, root.winfo_screenwidth() - 32)
        height = min(790, root.winfo_screenheight() - 86)
        root.geometry(f"{width}x{height}")
        root.minsize(870, 630)
        root.protocol("WM_DELETE_WINDOW", self.close)
        self.draw()
        self.retry_button.configure(state="disabled")
        self.fill(profile({}))
        root.after(70, self.pump)
        root.after(100, self.check_docker_installation)

    def draw(self):
        ttk.Style().configure("Title.TLabel", font=("Segoe UI", 18, "bold"))
        panel = ttk.Frame(self.root, padding=(14, 10))
        panel.pack(fill="both", expand=True)
        header = ttk.Frame(panel)
        header.pack(fill="x")
        ttk.Label(header, text="Сборщик игровых пакетов", style="Title.TLabel").pack(side="left")
        self.docker_status = tk.StringVar(value="Docker · проверка")
        ttk.Button(header, textvariable=self.docker_status, command=lambda: self.check_docker_installation(True)).pack(side="right")
        toolbar = ttk.Frame(panel, padding=(0, 8))
        toolbar.pack(fill="x")
        for label, command in (("Новый", self.new), ("Сохранить", self.save),
                               ("Импортировать…", self.import_), ("Экспортировать…", self.export)):
            self.button(toolbar, label, command)
        self.profile_label = ttk.Label(toolbar)
        self.profile_label.pack(side="right", padx=5)
        panes = ttk.Panedwindow(panel, orient="vertical")
        panes.pack(fill="both", expand=True)
        top = ttk.Frame(panes)
        bottom = ttk.Frame(panes)
        panes.add(top, weight=4)
        panes.add(bottom, weight=2)
        notebook = ttk.Notebook(top)
        notebook.pack(fill="both", expand=True)
        common = self.tab(notebook, "Профиль")
        rpm = self.tab(notebook, "RPM · Аврора")
        apk = self.tab(notebook, "Android APK")
        sign = self.tab(notebook, "Подпись пакетов")
        self.field(common, "name", "Имя игры")
        self.field(common, "package", "ID пакета RPM")
        self.field(common, "version", "Версия игры для RPM")
        self.field(common, "output", "Папка результатов", "directory")
        self.group(common, "Форматы", (("rpm_enabled", "RPM · Аврора"), ("apk_enabled", "Android APK")))
        self.field(rpm, "rpm_system", "Целевая система", (DEFAULT["rpm_system"],))
        self.group(rpm, "Архитектуры", tuple((arch, arch) for arch in MATRIX["targets"]), "rpm_arches")
        self.field(rpm, "rpm_mode", "Входные файлы",
                   {"ready": "Готовая сборка", "source": "Проект с командой Bash", "godot": "Проект Godot 4.4.1"})
        self.field(rpm, "rpm_root", "Папка сборки / проекта", "directory")
        self.field(rpm, "rpm_arch_dir", "Подпапка для архитектуры")
        self.field(rpm, "rpm_exe", "Исполняемый файл (ELF)")
        self.field(rpm, "rpm_icons", "Папка иконок 86/108/128/172", "directory")
        self.field(rpm, "rpm_files", "Ресурсы (один путь на строку)", "text")
        self.field(rpm, "rpm_command", "Команда сборки в Docker", "text")
        self.field(rpm, "rpm_spec", "Свой spec (при необходимости)", "file")
        self.field(rpm, "rpm_license", "Лицензия")
        self.field(rpm, "rpm_release", "Номер выпуска RPM")
        self.field(rpm, "rpm_requires", "Зависимости RPM (Requires)")
        self.field(rpm, "rpm_permissions", "Права Авроры (через ;)")
        self.field(rpm, "rpm_arguments", "Аргументы запуска")
        self.group(rpm, "Общие библиотеки", (("rpm_common", "freetype + xkbcommon из SDK ППО"),))
        self.field(apk, "apk_mode", "Тип проекта", {"godot": "Godot 4 · экспорт Android", "gradle": "Android · Gradle Wrapper"})
        self.field(apk, "apk_root", "Папка Android / Godot-проекта", "directory")
        self.field(apk, "apk_variant", "Вариант", ("debug", "release"))
        self.group(apk, "Архитектуры Android", tuple((abi, abi) for abi in ABIS), "apk_abis")
        self.field(apk, "apk_id", "Android package ID")
        self.field(apk, "apk_version", "Версия Android (versionName)")
        self.field(apk, "apk_code", "Код версии Android")
        self.field(apk, "apk_sdk", "Папка Android SDK", "directory")
        self.field(apk, "apk_jdk", "Папка JDK", "directory")
        self.field(apk, "godot", "Godot (для экспорта)", "file")
        self.field(apk, "godot_preset", "Название пресета Godot")
        self.field(apk, "gradle_module", "Модуль Gradle")
        self.field(apk, "gradle_apk", "Путь APK (если нужен явный)")
        self.group(apk, "Настройки Gradle", (("gradle_override", "Проект принимает свойства gameBuilder…"),))
        self.note(sign, "Данные подписи хранятся только в памяти. Для release Godot укажите все четыре поля.")
        self.note(sign, "Gradle может использовать подпись проекта или указанный здесь ключ.")
        self.field(sign, "keystore", "Файл keystore", "file", secret=True)
        self.field(sign, "alias", "Псевдоним ключа (alias)", secret=True)
        self.field(sign, "store_password", "Пароль keystore", secret=True, mask=True)
        self.field(sign, "key_password", "Пароль ключа", secret=True, mask=True)
        self.note(sign, "RPM по умолчанию получает тестовую подпись Regular из SDK Авроры.")
        self.field(sign, "rpm_key", "Ключ RPM Regular (.pem)", "file", secret=True)
        self.field(sign, "rpm_cert", "Сертификат RPM Regular (.pem)", "file", secret=True)
        self.field(sign, "rpm_ca", "Корневой сертификат RPM (.pem)", "file", secret=True)
        controls = ttk.Frame(bottom, padding=(0, 7))
        controls.pack(fill="x")
        self.button(controls, "Проверить", lambda: self.start("verify"))
        self.button(controls, "Собрать выбранное", lambda: self.start("selected"))
        self.button(controls, "Собрать для всех поддерживаемых целей", lambda: self.start("all"))
        self.retry_button = self.button(controls, "Повторить ошибки", lambda: self.start("retry"))
        self.stop_button = ttk.Button(controls, text="Отменить", state="disabled", command=self.stop)
        self.stop_button.pack(side="left", padx=(0, 4))
        ttk.Button(controls, text="Папка результатов", command=self.open_output).pack(side="right")
        self.progress = ttk.Progressbar(bottom, mode="determinate")
        self.progress.pack(fill="x")
        self.status = tk.StringVar(value="Готово")
        ttk.Label(bottom, textvariable=self.status).pack(anchor="w", pady=3)
        lists = ttk.Notebook(bottom)
        lists.pack(fill="both", expand=True)
        result_panel = ttk.Frame(lists)
        log_panel = ttk.Frame(lists)
        lists.add(result_panel, text="Цели и результаты")
        lists.add(log_panel, text="Журнал")
        self.results = ttk.Treeview(result_panel, columns=("target", "status", "message"), show="headings", height=4)
        for col, label, width in (("target", "Цель", 160), ("status", "Состояние", 115), ("message", "Результат", 680)):
            self.results.heading(col, text=label)
            self.results.column(col, width=width, stretch=(col == "message"))
        scrollbar = ttk.Scrollbar(result_panel, command=self.results.yview)
        self.results.configure(yscrollcommand=scrollbar.set)
        scrollbar.pack(side="right", fill="y")
        self.results.pack(fill="both", expand=True)
        self.log = tk.Text(log_panel, state="disabled", height=6, wrap="word")
        scrollbar = ttk.Scrollbar(log_panel, command=self.log.yview)
        self.log.configure(yscrollcommand=scrollbar.set)
        scrollbar.pack(side="right", fill="y")
        self.log.pack(fill="both", expand=True)

    def button(self, parent, text, command):
        button = ttk.Button(parent, text=text, command=command)
        button.pack(side="left", padx=(0, 4))
        self.actions.append(button)
        return button

    def tab(self, notebook, name):
        frame = ttk.Frame(notebook)
        notebook.add(frame, text=name)
        canvas = tk.Canvas(frame, highlightthickness=0, background=ttk.Style().lookup("TFrame", "background"))
        bar = ttk.Scrollbar(frame, command=canvas.yview)
        canvas.configure(yscrollcommand=bar.set)
        bar.pack(side="right", fill="y")
        canvas.pack(side="left", fill="both", expand=True)
        inner = ttk.Frame(canvas, padding=10)
        window = canvas.create_window((0, 0), window=inner, anchor="nw")
        inner.columnconfigure(1, weight=1)
        inner.bind("<Configure>", lambda _: canvas.configure(scrollregion=canvas.bbox("all")))
        canvas.bind("<Configure>", lambda event: canvas.itemconfigure(window, width=event.width))

        def wheel(event):
            # Keep scrolling the active form when the pointer is over an entry.
            widget = self.root.winfo_containing(event.x_root, event.y_root)
            if widget is not None and str(widget).startswith(str(frame)) and not isinstance(widget, tk.Text):
                units = -event.delta // 120 if event.delta else (-1 if event.num == 4 else 1)
                canvas.yview_scroll(units, "units")
                return "break"
            return None

        for sequence in ("<MouseWheel>", "<Button-4>", "<Button-5>"):
            self.root.bind_all(sequence, wheel, add="+")
        return inner

    def note(self, parent, text):
        ttk.Label(parent, text=text).grid(row=parent.grid_size()[1], column=0, columnspan=3, sticky="w", pady=4)

    def field(self, parent, key, label, kind=None, *, secret=False, mask=False):
        row = parent.grid_size()[1]
        ttk.Label(parent, text=label).grid(row=row, column=0, sticky="nw", pady=4, padx=(0, 10))
        values = self.signing if secret else self.vars
        if kind == "text":
            widget = tk.Text(parent, height=2, width=30, wrap="word")
            values[key] = widget
        else:
            variable = tk.StringVar()
            values[key] = variable
            if isinstance(kind, (dict, tuple)):
                widget = ttk.Combobox(parent, state="readonly", textvariable=variable,
                                      values=tuple(kind.values()) if isinstance(kind, dict) else kind)
                if isinstance(kind, dict):
                    self.groups[key] = kind
            else:
                widget = ttk.Entry(parent, textvariable=variable, show="•" if mask else "")
        widget.grid(row=row, column=1, sticky="ew", pady=2)
        if kind in ("file", "directory"):
            ttk.Button(parent, text="Выбрать…", command=lambda: self.browse(values[key], kind)).grid(
                row=row, column=2, padx=(7, 0), pady=2)

    def group(self, parent, label, items, key=None):
        row = parent.grid_size()[1]
        ttk.Label(parent, text=label).grid(row=row, column=0, sticky="w", pady=4, padx=(0, 10))
        frame = ttk.Frame(parent)
        frame.grid(row=row, column=1, sticky="w")
        options = {}
        for item, caption in items:
            variable = tk.BooleanVar()
            ttk.Checkbutton(frame, text=caption, variable=variable).pack(side="left", padx=(0, 8))
            options[item] = variable
        if key:
            self.vars[key] = options
        else:
            self.vars.update(options)

    def browse(self, variable, kind):
        result = (filedialog.askdirectory(parent=self.root) if kind == "directory"
                  else filedialog.askopenfilename(parent=self.root))
        if result:
            variable.set(result)

    def fill(self, data):
        for key, variable in self.vars.items():
            value = data[key]
            if isinstance(variable, dict):
                for choice, flag in variable.items():
                    flag.set(choice in value)
            elif isinstance(variable, tk.Text):
                variable.delete("1.0", "end")
                variable.insert("1.0", value)
            else:
                variable.set(self.groups.get(key, {}).get(value, value))
        for variable in self.signing.values():
            variable.set("")
        self.profile_label.configure(text=self.filename.name if self.filename else "Новый профиль")

    def values(self):
        data = {}
        for key, variable in self.vars.items():
            if isinstance(variable, dict):
                data[key] = [choice for choice, flag in variable.items() if flag.get()]
            elif isinstance(variable, tk.Text):
                data[key] = variable.get("1.0", "end-1c")
            else:
                value = variable.get()
                choices = {label: item for item, label in self.groups.get(key, {}).items()}
                data[key] = choices.get(value, value)
        return profile(data)

    def new(self):
        self.filename = None
        self.fill(profile({}))

    def import_(self):
        path = filedialog.askopenfilename(parent=self.root, filetypes=[("Профиль игры", "*.json")])
        if path:
            self.import_path(Path(path))

    def import_path(self, path):
        try:
            data = load_profile(path)
        except (ValueError, OSError, BuildError) as exc:
            messagebox.showerror("Импорт профиля", str(exc), parent=self.root)
            return
        self.filename = path
        self.fill(data)

    def save(self):
        self.write_profile(False)

    def export(self):
        self.write_profile(True)

    def write_profile(self, export):
        path = None if export else self.filename
        if not path:
            chosen = filedialog.asksaveasfilename(parent=self.root, defaultextension=".json",
                                                  filetypes=[("Профиль игры", "*.json")])
            if not chosen:
                return
            path = Path(chosen)
        try:
            save_profile(path, self.values())
        except (OSError, BuildError) as exc:
            messagebox.showerror("Сохранение профиля", str(exc), parent=self.root)
            return
        if not export:
            self.filename = path
            self.profile_label.configure(text=path.name)
        self.status.set(f"Профиль сохранён: {path}")

    def check_docker_installation(self, manual=False):
        if self.running:
            return
        if manual:
            self.opened_download = False
        self.docker_status.set("Docker · проверка")

        def probe():
            try:
                docker_check(Runner(lambda _: None, threading.Event()))
            except NoDocker:
                self.events.put(("docker", "Docker · скачать", True))
            except BuildError:
                self.events.put(("docker", "Docker · служба недоступна", False))
            else:
                self.events.put(("docker", "Docker · Linux готов", False))
        threading.Thread(target=probe, daemon=True).start()

    def start(self, mode):
        if self.running:
            return
        p = self.values()
        if mode == "retry":
            targets, verify = self.retry
        else:
            rpms = list(MATRIX["targets"]) if mode == "all" else p["rpm_arches"]
            targets = ([("rpm", arch) for arch in rpms] if p["rpm_enabled"] else [])
            if p["apk_enabled"]:
                targets.append(("apk", p["apk_variant"]))
            verify = mode == "verify"
            if p["rpm_enabled"] and not rpms:
                self.status.set("Выберите хотя бы одну архитектуру RPM.")
                return
        if not targets or not p["output"].strip():
            self.status.set("Выберите формат и укажите папку результатов.")
            return
        self.cancel.clear()
        self.running = True
        if mode != "retry":
            self.results.delete(*self.results.get_children())
            self.log.configure(state="normal")
            self.log.delete("1.0", "end")
            self.log.configure(state="disabled")
        self.failed = []
        self.progress.configure(maximum=len(targets), value=0)
        for button in self.actions:
            button.configure(state="disabled")
        self.stop_button.configure(state="normal")
        self.status.set("Проверка окружения" if verify else "Сборка запущена")
        for target in targets:
            iid, caption = self.target_label(target)
            if self.results.exists(iid):
                self.results.item(iid, values=(caption, "В очереди", ""))
            else:
                self.results.insert("", "end", iid=iid, values=(caption, "В очереди", ""))
        signing = {name: var.get() for name, var in self.signing.items()}
        threading.Thread(target=self.work, args=(p, targets, signing, verify), daemon=True).start()

    @staticmethod
    def target_label(target):
        kind, choice = target
        return f"{kind}-{choice}", f"{kind.upper()} · {choice}"

    def work(self, p, targets, signing, verify):
        runner = Runner(lambda line: self.events.put(("log", line)), self.cancel)
        failures = []
        stopped = False
        for count, target in enumerate(targets, 1):
            kind, choice = target
            self.events.put(("result", target, "В работе", "", count - 1))
            try:
                path = (build_rpm(p, choice, runner, verify, signing) if kind == "rpm"
                        else build_apk({**p, "apk_variant": choice}, signing, runner, verify))
                status, detail = "Готово", str(path) if path else "Проверка пройдена"
            except Cancelled:
                status, detail = "Отменено", "Сборка остановлена"
                stopped = True
            except NoDocker as exc:
                status, detail = "Ошибка", str(exc)
                self.events.put(("docker", "Docker · скачать", True))
            except (BuildError, OSError, ValueError) as exc:
                status, detail = "Ошибка", str(exc)
            except Exception as exc:
                status, detail = "Ошибка", f"Внутренняя ошибка сборщика ({type(exc).__name__})."
            if status != "Готово":
                failures.append(target)
                self.events.put(("log", detail))
            self.events.put(("result", target, status, detail, count))
        self.events.put(("done", failures, len(targets), verify, stopped))

    def pump(self):
        for _ in range(200):
            try:
                event, *args = self.events.get_nowait()
            except queue.Empty:
                break
            if event == "log":
                self.log.configure(state="normal")
                self.log.insert("end", args[0] + "\n")
                self.log.see("end")
                self.log.configure(state="disabled")
            elif event == "docker":
                label, missing = args
                self.docker_status.set(label)
                if missing and not self.opened_download:
                    self.opened_download = True
                    webbrowser.open(DOCKER_URL)
            elif event == "result":
                target, status, detail, count = args
                iid, caption = self.target_label(target)
                self.results.item(iid, values=(caption, status, detail))
                self.progress.configure(value=count)
                if status == "В работе" and not self.cancel.is_set():
                    self.status.set(f"{caption} · цель {count + 1} из {int(float(self.progress['maximum']))}")
            elif event == "done":
                failures, total, verify, stopped = args
                self.running = False
                self.failed = failures
                self.retry = (failures, verify) if failures else None
                for button in self.actions:
                    button.configure(state="normal")
                self.retry_button.configure(state="normal" if failures else "disabled")
                self.stop_button.configure(state="disabled")
                prefix = "Отменено" if stopped else ("Проверка завершена" if verify else "Сборка завершена")
                self.status.set(f"{prefix} · успешно {total - len(failures)} из {total}")
        self.root.after(70, self.pump)

    def stop(self):
        self.cancel.set()
        self.status.set("Останавливаю процессы…")

    def open_output(self):
        value = self.vars["output"].get()
        if not value.strip():
            self.status.set("Укажите папку результатов.")
            return
        try:
            path = Path(value).resolve()
            path.mkdir(parents=True, exist_ok=True)
            if os.name == "nt":
                os.startfile(path)
            else:
                subprocess.Popen(["xdg-open", path])
        except OSError as exc:
            self.status.set(f"Не удалось открыть папку: {exc}")

    def close(self):
        if self.running:
            self.stop()
            self.root.after(200, self.close)
        else:
            self.root.destroy()


if __name__ == "__main__":
    import sys

    window = tk.Tk()
    app = BuilderApp(window)
    if len(sys.argv) > 1:
        app.import_path(Path(sys.argv[1]))
    window.mainloop()
