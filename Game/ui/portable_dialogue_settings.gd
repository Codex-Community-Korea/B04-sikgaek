extends VBoxContainer
## Session-only invite entry; never displays the accepted code or persists it.
const Session = preload("res://player/trail/portable_dialogue_session.gd")
var editor := LineEdit.new()
var status := Label.new()

func configure(font: Font) -> void:
	add_theme_constant_override("separation",4)
	var heading := Label.new()
	heading.text="AI 등산객 대사 (선택)"
	heading.add_theme_font_override("font",font)
	add_child(heading)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",6)
	add_child(row)
	editor.placeholder_text="체험용 초대 코드"
	editor.secret=true
	editor.max_length=96
	editor.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	editor.custom_minimum_size.x=114.0
	editor.add_theme_font_override("font",font)
	editor.text_submitted.connect(_apply)
	row.add_child(editor)
	var apply := Button.new()
	apply.text="적용"
	apply.add_theme_font_override("font",font)
	apply.pressed.connect(func(): _apply(editor.text))
	row.add_child(apply)
	var remove := Button.new()
	remove.text="끄기"
	remove.add_theme_font_override("font",font)
	remove.pressed.connect(_clear)
	row.add_child(remove)
	status.add_theme_font_override("font",font)
	add_child(status)
	clean_input()

func clean_input() -> void:
	editor.clear()
	status.text="이번 실행에만 적용됨" if Session.enabled() else "기본 대사 사용"

func _apply(value: String) -> void:
	if Session.accept_code(value):
		clean_input()
		return
	editor.clear()
	status.text="코드 형식을 확인하세요"

func _clear() -> void:
	Session.clear_code()
	clean_input()
