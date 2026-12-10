extends PanelContainer
## One spoken line at a time, anchored below the view of the fisherman.

const Style := preload("res://src/ui/style.gd")
const Game := preload("res://src/game.gd")
const LESSON := [
	"반갑네. 이 물목에선 배 그림자만 보여도 반가워. 어디까지 가는 길인가?",
	"낚시왕이 되겠다고? 허허, 나도 그 말 한마디 하고 항구를 떠났지. 그때 내 낚싯대는 자네 것만도 못했네.",
	"남들은 내 배에 다가오면 제일 큰 놈부터 보여 달라는데, 자넨 아까부터 내 손만 보고 있구먼.",
	"궁금하면 가까이 와서 보게. 나도 옛날에 어느 노인이 뱃전을 내줘서 이 손질법을 배웠네. 오늘은 내 차례로군.",
	"자, 여기 한 점 떼어 쥐어 보게. 그래, 그만큼이면 돼. 바늘 끝은 살짝 남기고… 옳지. 그 손맛을 기억하게.",
	Game.MASTER_LESSON,
	"항구에서 자네 이름을 들으면 나도 자랑 한 번 해야겠군. 그 친구 미끼는 내가 가르쳤다고.\n순풍을 비네!",
]
const REVISIT := [
	"또 만났군. 그날 가르쳐 준 미끼는 좀 써 봤나?",
	"다음에 배를 댈 땐 자네가 낚은 얘길 들려주게. 오늘은 입질이 좋을 것 같구먼.",
]

var _lines: Array = []
var _index := 0
var _speech: Label
var _prompt: Label


func _ready() -> void:
	anchor_left = 0.18
	anchor_right = 0.82
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_top = -225.0
	offset_bottom = -40.0
	theme = Style.theme()
	add_theme_stylebox_override("panel", Style.glass(20.0))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)
	# Speaker plate, like a console game's name box.
	col.add_child(Style.ribbon("낚시 고수", "", Style.GOLD_DARK))
	_speech = Style.label("", 25, Style.CREAM, 600)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_speech)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	foot.add_theme_constant_override("separation", 9)
	col.add_child(foot)
	foot.add_child(Style.keycap("E", 18))
	_prompt = Style.hud_title("", 20, Style.CREAM)
	foot.add_child(_prompt)


func begin(already_learned: bool) -> void:
	_lines = REVISIT if already_learned else LESSON
	_index = 0
	_show_line()


## Returns true once the player acknowledges the farewell.
func advance() -> bool:
	_index += 1
	if _index == _lines.size():
		return true
	_show_line()
	return false


func _show_line() -> void:
	_speech.text = _lines[_index]
	_prompt.text = "끝" if _index == _lines.size() - 1 else "다음"
