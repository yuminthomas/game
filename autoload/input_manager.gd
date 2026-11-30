extends Node
## 입력 시스템: 키 배치(메이플식 키→기능), 재설정, 선입력 버퍼, 설정 저장. GDD 5-1, 12-4.
## 3단계: PC 는 AOS 방식(마우스 이동·공격 + 키보드 스킬), 모바일은 터치 버튼. 마우스·터치는
## virtual_press/virtual_release 로 같은 기능 이름을 눌러 선입력 버퍼와 '누르고 있기'를 그대로 쓴다. docs/CONTROLS.md

signal bindings_changed

const MOVE_ACTIONS := ["move_up", "move_down", "move_left", "move_right"]
const REQUIRED := ["attack", "dash", "menu"]   # 비울 수 없는 기능 (이동은 별도 고정)
## 배정 가능한 기능 목록. 키 설정창 아래 팔레트에 이 순서로 나온다.
const BINDABLE := {
	"basic": ["attack", "dash", "parry", "interact"],
	"skill": ["slot_skill_1", "slot_skill_2", "slot_skill_3", "slot_skill_4", "slot_chrono_1", "slot_chrono_2"],
	"item": ["item_potion", "item_herb", "item_candy"],
	"window": ["win_inventory", "win_equipment", "win_stats", "win_skills", "win_keyconfig", "win_worldmap", "win_codex", "minimap", "menu"],
}
## 키 배치 판(버전). 저장된 배치의 버전이 낮으면 새 기본 배치로 바꾼다.
const KEYMAP_VERSION := 3
## 기본 배치 (6단계): 기본 공격 Space(커서 방향, 연타 콤보, 누르고 있으면 차지), 대시 Shift, 패링 E, 상호작용 R,
## 스킬 A S D F / Q W. 마우스는 좌·우 모두 이동(누르고 있으면 따라감), 몬스터를 누르면 다가가 공격. X 도 공격.
const DEFAULT_KEYS := {
	KEY_SPACE: "attack", KEY_X: "attack", KEY_SHIFT: "dash", KEY_E: "parry", KEY_R: "interact",
	KEY_A: "slot_skill_1", KEY_S: "slot_skill_2", KEY_D: "slot_skill_3", KEY_F: "slot_skill_4",
	KEY_Q: "slot_chrono_1", KEY_W: "slot_chrono_2",
	KEY_1: "item_potion", KEY_2: "item_herb", KEY_3: "item_candy",
	KEY_I: "win_inventory", KEY_C: "win_equipment", KEY_T: "win_stats", KEY_K: "win_skills",
	KEY_O: "win_keyconfig", KEY_M: "win_worldmap", KEY_J: "win_codex", KEY_TAB: "minimap", KEY_ESCAPE: "menu",
}
## WASD 이동을 켜면 W A S D 에 있던 기능을 이 순서대로 빈 키로 옮긴다
const WASD_FALLBACK := [KEY_Z, KEY_V, KEY_G, KEY_B, KEY_H, KEY_N, KEY_Y, KEY_U]
const ARROWS := {KEY_UP: "move_up", KEY_DOWN: "move_down", KEY_LEFT: "move_left", KEY_RIGHT: "move_right"}
const WASD := {KEY_W: "move_up", KEY_S: "move_down", KEY_A: "move_left", KEY_D: "move_right"}

var keymap := {}            # keycode(int) -> action(String)
var wasd := false
var blocked := false        # 콘솔 입력 중 등 게임 입력 차단
var _pressed_at := {}       # action -> 눌린 시각(초)
var _virtual_held := {}     # 마우스·터치로 누르고 있는 기능
var last_device := "keyboard"   # keyboard / mouse / touch

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_bindings()

func all_actions() -> Array:
	var out := MOVE_ACTIONS.duplicate()
	for cat in BINDABLE: out += BINDABLE[cat]
	return out

func move_keys() -> Dictionary:
	return WASD if wasd else ARROWS

# ---------- 저장/불러오기 ----------
func load_bindings() -> void:
	wasd = Settings.get_value("control", "wasd", false)
	var saved = Settings.get_value("keys", "map", null)
	keymap = {}
	var old_version := int(Settings.get_value("keys", "version", 1))
	if old_version < KEYMAP_VERSION:
		saved = null      # 1·2단계 배치 → 새 AOS 기본 배치로
		Settings.set_value("keys", "version", KEYMAP_VERSION, false)
	if saved is Dictionary and not saved.is_empty():
		for k in saved: keymap[int(k)] = String(saved[k])
	else:
		keymap = DEFAULT_KEYS.duplicate()
		if wasd: _strip_move_keys(keymap)
	_apply()

func save_bindings() -> void:
	var out := {}
	for k in keymap: out[str(k)] = keymap[k]
	Settings.set_value("keys", "map", out, false)
	Settings.set_value("control", "wasd", wasd)

func defaults() -> Dictionary:
	var d := DEFAULT_KEYS.duplicate()
	if wasd: _strip_move_keys(d)
	return d

## WASD 이동 모드: W A S D 에 있던 기능을 빈 키로 옮긴다 (없어지지 않게)
static func _strip_move_keys(map: Dictionary) -> void:
	for k in WASD:
		if not map.has(k): continue
		var action: String = map[k]
		map.erase(k)
		for fk in WASD_FALLBACK:
			if not map.has(fk):
				map[fk] = action
				break

## 편집용 복사본을 검증해서 적용. 필수 기능이 빠졌으면 그 이름 목록을 돌려준다.
func missing_required(map: Dictionary) -> Array:
	var have := map.values()
	var miss := []
	for r in REQUIRED:
		if not r in have: miss.append(r)
	return miss

func commit(map: Dictionary, use_wasd: bool) -> Array:
	var miss := missing_required(map)
	if not miss.is_empty(): return miss
	wasd = use_wasd
	keymap = map.duplicate()
	if wasd: _strip_move_keys(keymap)
	_apply()
	save_bindings()
	return []

## 키에 기능 배치. 기능이 이미 다른 키에 있으면 서로 자리를 바꾼다 (GDD 12-4).
static func assign(map: Dictionary, keycode: int, action: String) -> void:
	var old_key := -1
	for k in map:
		if map[k] == action: old_key = k
	var displaced = map.get(keycode)
	map[keycode] = action
	if old_key != -1 and old_key != keycode:
		if displaced != null: map[old_key] = displaced
		else: map.erase(old_key)

func _apply() -> void:
	for a in all_actions():
		if not InputMap.has_action(a): InputMap.add_action(a, 0.2)
		InputMap.action_erase_events(a)
	var mk := move_keys()
	for k in mk: _add_key(mk[k], k)
	if wasd:
		for k in ARROWS: _add_key(ARROWS[k], k)   # WASD 모드에서도 방향키 이동은 유지
	for k in keymap:
		if keymap[k] in all_actions(): _add_key(keymap[k], k)
	bindings_changed.emit()

func _add_key(action: String, keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action, ev)

## 설정에서 WASD 이동 켜기/끄기 (켜면 W A S D 에 있던 기능을 빈 키로 옮긴다)
func set_wasd(on: bool) -> void:
	wasd = on
	if on: _strip_move_keys(keymap)
	_apply()
	save_bindings()

func key_for(action: String) -> int:
	for k in keymap:
		if keymap[k] == action: return k
	return -1

const SHORT := {KEY_SPACE: "Spc", KEY_ESCAPE: "Esc", KEY_TAB: "Tab", KEY_SHIFT: "Shft", KEY_CTRL: "Ctrl", KEY_ALT: "Alt",
	KEY_ENTER: "Ent", KEY_BACKSPACE: "BS", KEY_QUOTELEFT: "`", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BRACKETLEFT: "[",
	KEY_BRACKETRIGHT: "]", KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/",
	KEY_BACKSLASH: "\\", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→"}

func key_label(keycode: int) -> String:
	if keycode < 0: return "-"
	if SHORT.has(keycode): return SHORT[keycode]
	return OS.get_keycode_string(keycode)

# ---------- 선입력 버퍼 ----------
func _process(_dt: float) -> void:
	if blocked: return
	var now := Time.get_ticks_msec() / 1000.0
	for a in all_actions():
		if Input.is_action_just_pressed(a): _pressed_at[a] = now

## 마우스·터치 버튼이 기능을 누름 (선입력 버퍼에 기록하고 '누르고 있음' 상태가 된다)
func virtual_press(action: String) -> void:
	if blocked: return
	_pressed_at[action] = Time.get_ticks_msec() / 1000.0
	_virtual_held[action] = true

func virtual_release(action: String) -> void:
	_virtual_held.erase(action)

func virtual_tap(action: String) -> void:
	virtual_press(action)
	virtual_release(action)

func release_all_virtual() -> void:
	_virtual_held.clear()

func buffer_time() -> float:
	return float(Settings.get_value("control", "input_buffer", Data.bal("control.input_buffer", 0.15)))

## 최근(버퍼 시간 안)에 눌렸으면 true. 소비하지 않는다.
func buffered(action: String) -> bool:
	if blocked or not _pressed_at.has(action): return false
	return Time.get_ticks_msec() / 1000.0 - _pressed_at[action] <= buffer_time()

## 버퍼에 있으면 꺼내 쓰고 true.
func consume(action: String) -> bool:
	if buffered(action):
		_pressed_at.erase(action)
		return true
	return false

func clear_buffer() -> void:
	_pressed_at.clear()

func held(action: String) -> bool:
	if blocked: return false
	if _virtual_held.has(action): return true
	return InputMap.has_action(action) and Input.is_action_pressed(action)

## 키보드 이동 (방향키는 항상, WASD 는 설정에서 켠 경우). 마우스·조이스틱 이동은 Controls 가 합친다.
func move_vector() -> Vector2:
	if blocked: return Vector2.ZERO
	var v := Vector2(Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	return v.normalized() if v.length() > 0.1 else Vector2.ZERO
