class_name UiTokens
extends RefCounted

## Дизайн-токены интерфейса — единственный источник правды для цветов, шрифтов,
## отступов, скруглений, движения и звуков. Тема Godot (ui/theme/game_theme.tres)
## генерируется из них: tools/generators/make_theme.gd. Руками тему не правим,
## в экранах и компонентах — никаких Color(…), #hex, длительностей и размеров шрифта
## мимо токенов (это проверяет tools/checks/check_ui.gd).
##
# ---------- Цвета: основа ----------

## Базовые цвета омской палитры
const FORTRESS_RED: Color = Color("b83232")
const SNOW_SILVER: Color = Color("e8edf0")
const NIGHT_GRAPHITE: Color = Color("252a30")
const IRTYSH_BLUE: Color = Color("397b9b")
const STEPPE_GOLD: Color = Color("d3a64a")

## Оттенки для состояний и контраста
const RED_DARK: Color = Color("762329")
const RED_LIGHT: Color = Color("f2dede")
const RED_PRESSED: Color = Color("98282e")
const GRAPHITE_LIGHT: Color = Color("414950")
const GRAPHITE_DARK: Color = Color("191d22")
const BLUE_DARK: Color = Color("28566c")
const BLUE_LIGHT: Color = Color("d7e6ed")
const GOLD_DARK: Color = Color("806127")
const GOLD_LIGHT: Color = Color("f1e3c3")
## Контрастные цвета деталей самоката
const SCOOTER_YELLOW: Color = Color("ffe14a")
const SCOOTER_PURPLE: Color = Color("7545a6")

## Семантические алиасы для темы и компонентов
const PRIMARY: Color = FORTRESS_RED
const PRIMARY_DARK: Color = RED_DARK
const PRIMARY_LIGHT: Color = RED_LIGHT
const PRIMARY_PRESSED: Color = RED_PRESSED
const WHITE: Color = SNOW_SILVER
const INK: Color = NIGHT_GRAPHITE
const OVERLAY: Color = Color(0.145, 0.165, 0.188, 0.62)
const DEEP: Color = NIGHT_GRAPHITE

# ---------- Цвета: роли ----------

## Жетоны, рекорды и предупреждения (графитовый текст на золоте)
const GOLD: Color = STEPPE_GOLD
## Жизни, удаление и ошибки
const DANGER: Color = FORTRESS_RED
const DANGER_DARK: Color = RED_DARK
const DANGER_PRESSED: Color = RED_PRESSED
const WARNING: Color = STEPPE_GOLD
## Выключенное состояние и нейтральные поверхности
const DISABLED: Color = Color("cbd2d7")
const DISABLED_TEXT: Color = Color("56616a")
const SURFACE: Color = SNOW_SILVER
const SURFACE_ALT: Color = Color("dce4e8")
const BORDER: Color = Color("9eafb8")
const TEXT_MUTED: Color = Color("52616b")
## Подсветка прозрачной кнопки под пальцем и в фокусе: primary с такой прозрачностью
## (видна на снеговом фоне и светлом оттенке красного)
const GHOST_TINT_ALPHA: float = 0.2
## Золотой акцент героя и игровых наград
const HERO_ACCENT: Color = STEPPE_GOLD

# ---------- Типографика ----------

## «Игровой» шрифт: заголовки, большие кнопки, логотип (Russo One, OFL)
const FONT_DISPLAY: String = "res://assets/fonts/RussoOne-Regular.ttf"
## Шрифт интерфейса: округлый и читаемый мелко (Nunito, OFL, переменная насыщенность)
const FONT_BODY: String = "res://assets/fonts/Nunito-Variable.ttf"
## Насыщенность Nunito: обычный текст и выделение
const WEIGHT_REGULAR: int = 600
const WEIGHT_BOLD: int = 800

## Размеры шрифта (логические px при экране 640×360; на телефоне 6" 11 px ≈ 1.6 мм)
## Заголовок экрана
const FONT_TITLE: int = 32
## Подзаголовок, название карточки
const FONT_SUBTITLE: int = 24
## Надпись на кнопке
const FONT_BUTTON: int = 20
## Основной текст
const FONT_BODY_SIZE: int = 16
## Подпись (цена, статус, пояснение)
const FONT_CAPTION: int = 13
## Мелкий (сноски, отладка) — меньше не бывает
const FONT_SMALL: int = 11
## Логотип «Попытайся покинуть Омск»
const FONT_LOGO: int = 44

## Обводка крупных GD-надписей (белый текст, обводка primary_dark), px
const TEXT_OUTLINE: int = 6
## Мягкая тень логотипа: сдвиг вниз, px
const TEXT_SHADOW_OFFSET: int = 3

# ---------- Отступы, скругления, обводки ----------

## Шкала отступов на базе 4 px
const SPACE_1: int = 4
const SPACE_2: int = 8
const SPACE_3: int = 12
const SPACE_4: int = 16
const SPACE_5: int = 24
const SPACE_6: int = 32
const SPACE_7: int = 48

## Скругления
const RADIUS_SMALL: int = 6
const RADIUS_MEDIUM: int = 12
const RADIUS_LARGE: int = 20
## «Круг»: больше половины любой кнопки — углы сливаются в окружность
const RADIUS_ROUND: int = 999

## Обводка кнопок и карточек (GD-стиль — толстая), px
const OUTLINE: int = 3
## Высота «тени» кнопки снизу: на столько кнопка «вдавливается» при нажатии, px
const BUTTON_DEPTH: int = 4
## Рамка фокуса (клавиатура, пульт): толщина и отступ от кнопки, px
const FOCUS_WIDTH: int = 3
const FOCUS_GAP: int = 3

## Минимальная зона касания, логических px. Экран 360 px по высоте на телефоне
## 6–6.7" — 44 px ≈ 7–8 мм: близко к рекомендациям Apple (44 pt) и Material (48 dp ≈ 9 мм)
const TOUCH_MIN: int = 44
const TOUCH_MARGIN: int = 16
const TOUCH_HEIGHT: int = 104
const TOUCH_ACTION_SIZE: int = 52
const TOUCH_ACTIONS_SIZE: Vector2 = Vector2(112, 78)
const TOUCH_STICK_TRAVEL: float = 23.0
const TOUCH_STICK_DEAD_ZONE: float = 4.0
const TOUCH_BACKDROP_EXTRA: int = 4
## Высота обычной кнопки и большой (главные действия)
const BUTTON_HEIGHT: int = 44
const BUTTON_HEIGHT_LARGE: int = 56
## Круглые кнопки: большая «Играть» и маленькие с иконкой
const ROUND_LARGE: int = 96
const ROUND_SMALL: int = 52
## Иконки: на кнопке и крупная
const ICON_SIZE: int = 24
const ICON_SIZE_LARGE: int = 40
## Тумблер: дорожка и ручка (зона касания — высота TOUCH_MIN)
const TOGGLE_WIDTH: int = 52
const TOGGLE_HEIGHT: int = 30
const TOGGLE_KNOB: int = 22
## Кольцо прогресса: диаметр и толщина обычного и маленького (в HUD)
const RING_SIZE: int = 64
const RING_WIDTH: int = 6
const RING_SIZE_SMALL: int = 36
const RING_WIDTH_SMALL: int = 4
## Значок (бейдж): высота и обводка (тоньше, чем у кнопок, — он мелкий)
const BADGE_HEIGHT: int = 22
const BADGE_OUTLINE: int = 2

# ---------- Окна поверх экрана ----------

## Ширина диалога (на узком экране — не шире экрана минус отступы SPACE_4)
const DIALOG_WIDTH: int = 360
## Диалог появляется с этого масштаба и пружинит к 1
const DIALOG_APPEAR_SCALE: float = 0.9
## Шторка: ширина (на узком экране — во всю ширину), высота не больше этой доли экрана,
## ручка сверху (ширина × высота, px)
const SHEET_WIDTH: int = 520
const SHEET_MAX_HEIGHT: float = 0.85
## Шторка настроек выше обычной: в ней вкладки и по нескольку строк, доля экрана
const SETTINGS_SHEET_HEIGHT: float = 0.94
## Шторка настроек: ширина числа справа от ползунка, px
const SETTINGS_VALUE_WIDTH: int = 44
const SHEET_HANDLE_WIDTH: int = 40
const SHEET_HANDLE_HEIGHT: int = 5
## Шторку смахивают к её краю экрана: закрывается, если утащили дальше этой доли её высоты
## или отпустили быстрее SHEET_FLING_SPEED (px/с)
const SHEET_DISMISS_SHARE: float = 0.3
const SHEET_FLING_SPEED: float = 600.0
## Тост: сколько висит, секунд
const TOAST_TIME: float = 2.0

# ---------- Экраны меню ----------

## Живой фон меню: скорость слоёв (px/с) — дальние дома, ближние, облака
const BACKGROUND_SPEED_FAR: float = 6.0
const BACKGROUND_SPEED_NEAR: float = 14.0
const BACKGROUND_SPEED_CLOUDS: float = 4.0
## Фон: дома — полупрозрачный красный (дальние бледнее), высота земли, px
const BACKGROUND_FAR_ALPHA: float = 0.16
const BACKGROUND_NEAR_ALPHA: float = 0.26
const BACKGROUND_GROUND: int = 14
## Карусель уровней: карточка, промежуток между карточками, боковые — меньше и бледнее
const CAROUSEL_CARD_WIDTH: int = 176
const CAROUSEL_CARD_HEIGHT: int = 180
const CAROUSEL_GAP: int = 16
const CAROUSEL_SIDE_SCALE: float = 0.84
const CAROUSEL_SIDE_ALPHA: float = 0.55
## Карусель: ширина мягкого затухания карточек к левому и правому краю, px
const CAROUSEL_EDGE_FADE: int = 56
## Сдвиг пальцем меньше этого — касание, а не листание, px
const DRAG_THRESHOLD: int = 8
## Листание: отпустили быстрее (px/с) — перелистнуть на соседнюю, даже если сдвиг мал
const SWIPE_SPEED: float = 400.0
## Карусель тянется за край не дальше этой доли шага (с сопротивлением)
const CAROUSEL_OVERSCROLL: float = 0.33
## Точки страниц под каруселью: диаметр и диаметр текущей
const PAGE_DOT: int = 8
const PAGE_DOT_CURRENT: int = 12
## «Дыхание» главной кнопки «Играть»: масштаб на вдохе и период (вдох + выдох), секунд
const PULSE_SCALE: float = 1.04
const BREATHE_PERIOD: float = 2.4
## «Дыхание» ряда круглых кнопок в главном меню: ещё медленнее и едва заметнее
const ROW_PULSE_SCALE: float = 1.015
const ROW_BREATHE_PERIOD: float = 4.5
## Магазин: карточка товара и превью на ней, px
const SHOP_CARD_WIDTH: int = 168
const SHOP_CARD_HEIGHT: int = 188
const SHOP_PREVIEW: int = 44
## Превью героя «дышит»: насколько вытягивается на вдохе (доля роста) и прыгает при «Надеть», px
const HERO_BREATHE: float = 0.04
const HERO_JUMP: int = 18
## Покупка: сколько жетонов летит из кошелька в карточку, их размер и время полёта, с
const COIN_FLY_COUNT: int = 5
const COIN_FLY_SIZE: int = 16
const COIN_FLY_TIME: float = 0.5
## Вспышка купленной карточки: во сколько раз ярче в начале (гасится «меньше вспышек»)
const FLASH_BRIGHTNESS: float = 1.6

# ---------- Игра: оверлеи и HUD ----------
## Пауза: снимок кадра под шторкой уменьшаем во столько раз — растянутый обратно, он размыт
const PAUSE_BLUR_DOWNSCALE: int = 12
## Конфетти (рекорд, финал): сколько бумажек, их размер, px, сила тяжести, px/с², и сколько живут, с
const CONFETTI_COUNT: int = 70
const CONFETTI_SIZE: Vector2 = Vector2(6, 3)
const CONFETTI_GRAVITY: float = 260.0
const CONFETTI_LIFE: float = 2.4
## Итоги уровня: пауза перед первой строкой и между строками, с; мерцание рекорда — раз и период, с
const TALLY_FIRST_DELAY: float = 0.3
const TALLY_ROW_DELAY: float = 0.25
const RECORD_BLINKS: int = 3
const RECORD_BLINK_TIME: float = 0.3
## Прозрачность рекорда в «тёмной» фазе мерцания
const RECORD_BLINK_ALPHA: float = 0.35
## HUD: отступ от краёв экрана, px; размер сердечка и иконки таймера, px
const HUD_MARGIN: int = 8
## Появление HUD при старте уровня: насколько группа слева ниже/выше своего места, px
const HUD_APPEAR_SHIFT: int = 8
const HUD_HEART_SIZE: int = 18
const HUD_ICON_SIZE: int = 18
const HUD_PROGRESS_TOP: int = 42
const HUD_PROGRESS_WIDTH: int = 148
const HUD_PROGRESS_HEIGHT: int = 8

## Нижняя панель редактора в раскрытом виде.
const EDITOR_DRAWER_HEIGHT: float = 140.0
## Сердечко «лопается»: раздувается до HEART_POP_SCALE и гаснет; вернулось — пружиной
const HEART_POP_SCALE: float = 1.5
## Кольцо бонуса в последние BONUS_WARNING_SECONDS: пульс (насколько больше, раз в секунду)
const BONUS_WARNING_SECONDS: float = 1.5
const BONUS_PULSE_SCALE: float = 0.12
const BONUS_PULSE_RATE: float = 3.0
## Кнопка паузы в HUD: видимый круг и зона касания, px
const PAUSE_BUTTON_SIZE: int = 32
const PAUSE_BUTTON_HIT: int = 48
## Подсказка в HUD: верх плашки, px (под таймером)
const HINT_TOP: int = 74
## Подсказка остаётся после выхода из зоны, чтобы игрок успел дочитать
const HINT_EXIT_HOLD: float = 2.0
## Сенсорная кнопка в покое полупрозрачна (не закрывает героя), нажатая — целиком
const TOUCH_IDLE_ALPHA: float = 0.9

# ---------- Движение ----------

## Длительности, секунд. Быстро — отклик (наведение, нажатие)
const DURATION_FAST: float = 0.12
## Обычно — смена состояния (тумблер, вкладка)
const DURATION_NORMAL: float = 0.2
## Плавно — появление экрана, карточек
const DURATION_SMOOTH: float = 0.3
## Шторка (выезд и уход)
const DURATION_SHEET: float = 0.35
## Самый долгий переход (в игру и обратно) — не больше
const DURATION_TRANSITION: float = 0.45
## Шторка в игру и из игры: опускается и поднимается (вместе — DURATION_TRANSITION,
## не больше полсекунды; сцена меняется, пока шторка закрывает экран)
const CURTAIN_COVER: float = 0.2
const CURTAIN_REVEAL: float = 0.25

## Кривые: появление — ease out, уход — ease in, смена состояния — ease in-out
const TRANS: Tween.TransitionType = Tween.TRANS_CUBIC
const EASE_APPEAR: Tween.EaseType = Tween.EASE_OUT
const EASE_LEAVE: Tween.EaseType = Tween.EASE_IN
const EASE_CHANGE: Tween.EaseType = Tween.EASE_IN_OUT

## Пружина для отклика (затухающее колебание): частота, Гц, и коэффициент затухания
## (1 — без перелёта, меньше — пружинит). Длительность — пока не успокоится
const SPRING_FREQUENCY: float = 3.0
const SPRING_DAMPING: float = 0.45
const SPRING_DURATION: float = 0.45

## Отклик кнопок: наведение и фокус — подъём и масштаб, нажатие — масштаб
const HOVER_SCALE: float = 1.05
const HOVER_LIFT: int = 2
const PRESS_SCALE: float = 0.95
## Элементы экрана появляются с этого масштаба и пружинят к 1 (UiMotion.pop_in)
const APPEAR_SCALE: float = 0.8

## «Лесенка»: задержка между появлением соседних элементов списка, секунд
const STAGGER: float = 0.04
## Пульсация (бонус кончается, «новый рекорд»), Гц
const PULSE_FREQUENCY: float = 2.0
## Сдвиг экранов при переходе (доля ширины экрана)
const SCREEN_SHIFT: float = 0.12
## Слой переходов (снимок экрана, шторка) — поверх всего, и HUD, и окон
const ROUTER_LAYER: int = 100
## Сдвиг страницы при смене вкладки, px
const PAGE_SHIFT: int = 32

## Вибрация при нажатии кнопки (если включена и поддерживается), мс
const HAPTIC_PRESS_MS: int = 12

# ---------- Отклик игры (game feel) ----------
# Все эффекты ниже — движение: при «Меньше анимаций» (UiMotion.reduced) они
# не создаются совсем. Вспышек здесь нет, поэтому «Меньше вспышек» их не касается.

## Тряска камеры при ударе врага: сила, px (амплитуда в каждую сторону)
const SHAKE_HIT: float = 5.0
## Тряска камеры при падении в яму: чуть слабее, герой и так возвращается на чекпоинт
const SHAKE_FALL: float = 3.0
## Время затухания тряски, секунд
const SHAKE_TIME: float = 0.18

## Микро-пауза в момент топота по врагу, секунд. Локальная: герой и враги
## замирают на пару физических кадров, Engine.time_scale не трогаем
const HITSTOP_TIME: float = 0.05
## С какого масштаба враг «пружинит» к обычному при гибели
const HIT_POP_SCALE: float = 1.15

## Всплывающие очки («+3» над врагом, «+1» над жетоном): подъём, px,
## и сколько живут, секунд
const POPUP_RISE: float = 24.0
const POPUP_TIME: float = 0.5

# ---------- Звуки интерфейса (имена файлов в assets/sounds/sfx) ----------

## Фокус перешёл на элемент (клавиатура, пульт)
const SOUND_FOCUS: StringName = &"ui_focus"
## Нажатие кнопки
const SOUND_PRESS: StringName = &"ui_press"
## «Назад», закрыть экран
const SOUND_BACK: StringName = &"ui_back"
## Открылась шторка, диалог
const SOUND_OPEN: StringName = &"ui_open"
## Закрылась шторка, диалог
const SOUND_CLOSE: StringName = &"ui_close"
## Тумблер переключён
const SOUND_TOGGLE: StringName = &"ui_toggle"
## Ползунок сдвинулся на деление (не чаще SLIDER_TICK_INTERVAL)
const SOUND_SLIDER_TICK: StringName = &"ui_tick"
## Получилось (сохранено, надето)
const SOUND_SUCCESS: StringName = &"ui_success"
## Нельзя (не хватает жетонов)
const SOUND_ERROR: StringName = &"ui_error"
## Покупка
const SOUND_PURCHASE: StringName = &"ui_purchase"
## Жетон в кошельке (счётчик прокручивается)
const SOUND_COIN: StringName = &"token"
## Тик ползунка не чаще, чем раз в столько секунд
const SLIDER_TICK_INTERVAL: float = 0.05
## Группа открытых окон поверх экрана (диалог, шторка): «Назад» закрывает верхнее
const OVERLAY_GROUP: StringName = &"ui_overlay"
## Папка иконок (белые SVG; имя иконки — имя файла без .svg)
const ICON_DIR: String = "res://assets/ui/icons/"


## Цвет с другой прозрачностью (для подсветок и затемнений из тех же токенов)
static func with_alpha(color: Color, alpha: float) -> Color:
	return Color(color, alpha)
