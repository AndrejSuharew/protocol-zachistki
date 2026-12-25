extends CanvasLayer

signal chat_finished

@export var messages_list: VBoxContainer
@export var scroll_container: ScrollContainer
@export var prompt_label: Label

# Точный текст переписки из вашего дизайн-документа
var dialogue_lines := [
	{"sender": "Йоханнес", "text": "Босс, у нас ЧП. Мы не можем связаться уже как 6 часов с командой обслуживания антенны связи. Никого, кто был отправлен ранее, не откликается."},
	{"sender": "Дмитрий", "text": "Ты учел вероятность нападения местного зверья?"},
	{"sender": "Йоханнес", "text": "Нет..."},
	{"sender": "Дмитрий", "text": "Йоханнес, ты остаешься за главного в мое отсутствие. Я со своим личным оружием поднимусь наверх и разберусь. Никому ни слова."},
	{"sender": "Йоханнес", "text": "А почему нам не попросить помощи СБ?"},
	{"sender": "Дмитрий", "text": "Не стоит рисковать расследованием ввиду халатности. Да и угадай кто станет тогда козлом отпущения? Разговор окончен."}
]

var current_index: int = 0
var is_active: bool = true

func _ready() -> void:
	# Ставим игру на паузу, пока идет переписка (сам узел IntroChat должен работать в паузе!)
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	show_next_message()

func _unhandled_input(event: InputEvent) -> void:
	if not is_active:
		return
	
	# Переключение реплик по ЛКМ, Пробелу или Enter
	var is_click : bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	var is_key : bool = event is InputEventKey and event.pressed and (event.keycode == KEY_SPACE or event.keycode == KEY_ENTER)
	
	if is_click or is_key:
		get_viewport().set_input_as_handled()
		if current_index < dialogue_lines.size():
			show_next_message()
		else:
			finish_chat()

func show_next_message() -> void:
	var line = dialogue_lines[current_index]
	current_index += 1
	
	var msg_label := RichTextLabel.new()
	msg_label.bbcode_enabled = true
	msg_label.fit_content = true
	msg_label.add_theme_font_size_override("normal_font_size", 20)
	msg_label.add_theme_font_size_override("bold_font_size", 20)
	
	# Выделяем имена разными цветами (Дмитрий - синий/голубой, Йоханнес - янтарный)
	var name_color := "#4da6ff" if line["sender"] == "Дмитрий" else "#ffaa33"
	msg_label.text = "[b][color=" + name_color + "]" + line["sender"] + ":[/color][/b] " + line["text"]
	
	messages_list.add_child(msg_label)
	
	# Прокручиваем чат вниз к новому сообщению
	await get_tree().process_frame
	scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)
	
	if current_index >= dialogue_lines.size():
		prompt_label.text = "[Нажмите ЛКМ или Пробел, чтобы начать миссию]"

func finish_chat() -> void:
	is_active = false
	get_tree().paused = false
	chat_finished.emit()
	queue_free() # Закрываем окно чата и передаем управление игроку
