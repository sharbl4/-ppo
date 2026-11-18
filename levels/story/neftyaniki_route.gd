extends RefCounted

## Order follows the mapped footpaths; bends change the side-on camera slice.
const LEGS: Array[StringName] = [
	&"NEFTE", &"APRIL", &"KHIMIK", &"KOROLEV", &"ZAOZERNAYA", &"CROSSING",
	&"TELECENTER", &"MIRA", &"MIRA_GLIDE", &"MIRA_FLIGHT", &"SIBADI", &"FOOD",
	&"MED", &"TERMINAL", &"CAMPUS",
	&"COURT", &"LOBBY", &"FLOOR2", &"FLOOR3", &"FLOOR4",
]

const DESTINATIONS: Dictionary = {
	&"NEFTE": "С площади Лицкевича сверни на улицу 22 Апреля",
	&"APRIL": "По тротуару 22 Апреля к ОМЦ «Химик»",
	&"KHIMIK": "Обойди «Химик» со стороны Королёва",
	&"KOROLEV": "По проспекту Королёва до светофора на Заозёрной",
	&"ZAOZERNAYA": "Вдоль Заозёрной к развязке",
	&"CROSSING": "Дождись «Газели» у ограждения и запрыгни на крышу",
	&"TELECENTER": "К Политеху по пешеходному обходу развязки",
	&"MIRA": "Мимо боковых выездов к СибАДИ",
	&"MIRA_GLIDE": "Возьми крылья у ограды и держи прыжок до посадки",
	&"MIRA_FLIGHT": "Взлети с помоста и приземлись на дальнем тротуаре",
	&"SIBADI": "Мимо СибАДИ к дому 7А",
	&"FOOD": "По тротуару к Медицинской академии",
	&"MED": "Мимо колонн Медакадемии к «Терминалу»",
	&"TERMINAL": "По тротуару Мира к остановке «Технический университет»",
	&"CAMPUS": "Мимо беляшной во двор главного корпуса",
	&"COURT": "Подойди к человеку в твоей куртке",
	&"LOBBY": "Пересеки вестибюль и поднимись на 2-й этаж",
	&"FLOOR2": "По лестнице на 3-й этаж",
	&"FLOOR3": "По лестнице на 4-й этаж",
	&"FLOOR4": "Выйди с лестницы в коридор 4-го этажа",
}

const STAIRS: Vector2 = Vector2(465, 665)
const LANDING_Y: float = 205.0
const FINISH_X: float = 495.0
const GUARD_X: float = 428.0
const GATES: Array[float] = [342.0, 268.0, 194.0]
const SIDE_GATE: float = 137.0
const CCTV_TIME: String = "18:47"
## Longitude, latitude of each slice on the map; indoor slices share the entrance.
const COORDINATES: Array[Vector2] = [
	Vector2(73.26504,55.03723), Vector2(73.27354,55.04004), Vector2(73.29459,55.04223),
	Vector2(73.30381,55.03874), Vector2(73.30953,55.03267), Vector2(73.30737,55.02665),
	Vector2(73.30743,55.02110), Vector2(73.30565,55.02134), Vector2(73.30424,55.02173),
	Vector2(73.30224,55.02255), Vector2(73.30088,55.02304), Vector2(73.29781,55.02407),
	Vector2(73.29582,55.02413), Vector2(73.29505,55.02506),
	Vector2(73.2917764,55.0265402), Vector2(73.29114,55.02641),
	Vector2(73.2909759,55.0263402),
	Vector2(73.2909759,55.0263402), Vector2(73.2909759,55.0263402), Vector2(73.2909759,55.0263402),
]


static func after(place: StringName) -> StringName:
	var index: int = LEGS.find(place)
	return LEGS[index + 1] if index >= 0 and index + 1 < LEGS.size() else &""


static func marker(index: int) -> Vector2:
	var at: Vector2 = COORDINATES[clampi(index, 0, COORDINATES.size() - 1)]
	var lat: float = deg_to_rad(at.y)
	var web_x: float = (at.x + 180.0) / 360.0 * 32768.0
	var web_y: float = (1.0 - log(tan(lat) + 1.0 / cos(lat)) / PI) * 16384.0
	# Match the crop of the OSM zoom-15 tiles used in the offline map.
	return (Vector2(web_x - 23052.0, web_y - 10356.0) * 256.0 - Vector2(112, 358)) / Vector2(1272, 1025)
