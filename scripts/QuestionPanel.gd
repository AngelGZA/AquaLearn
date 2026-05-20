extends Control
class_name QuestionPanel

const SFX_CORRECT: AudioStream = preload("res://assets/audio/sfx/sfx_correct.wav")
const SFX_WRONG: AudioStream = preload("res://assets/audio/sfx/sfx_wrong.wav")

signal answered(correct: bool)

@onready var prompt_label: Label = $Panel/Margin/VBox/Prompt
# Etiqueta con la materia (ej: Matemáticas, Ciencias, etc.)
@onready var subject_label: Label = $Panel/Margin/VBox/Subject
#@onready var timer_label: Label = $Panel/Margin/VBox/Timer
@onready var timer_bar: ProgressBar = $Panel/Margin/VBox/TimerBar
@onready var fact_panel : TextureRect = $Panel/FactPanel
@onready var fact_label: Label = $Panel/FactPanel/FactMargin/FactLabel
@onready var continue_button: TextureButton = $Panel/FactPanel/ContinueButton
@onready var option_buttons: Array[Button] = [
	$Panel/Margin/VBox/Options/Opt0 as Button,
	$Panel/Margin/VBox/Options/Opt1 as Button,
	$Panel/Margin/VBox/Options/Opt2 as Button,
	$Panel/Margin/VBox/Options/Opt3 as Button
]

var current_question := {}
var selected_index := 0
var time_left := 10.0
var running := false
var last_fact_index:= -1 

func _ready(): 
	randomize()
	_setup_audio()
	fact_panel.visible = false 
	continue_button.pressed.connect(_on_continue_pressed)
	_connect_option_buttons()
	continue_button.focus_mode = Control.FOCUS_ALL


func _connect_option_buttons() -> void:
	# Conectar botones para que con 1 click se seleccione y se responda.
	for i: int in range(option_buttons.size()):
		var b: Button = option_buttons[i]
		# Asegura que reciban focus (y se vea el estilo focus).
		b.focus_mode = Control.FOCUS_ALL
		# Si el mouse pasa o entra el focus, actualizamos la selección.
		b.focus_entered.connect(_on_option_focused.bind(i))
		b.mouse_entered.connect(_on_option_hovered.bind(i))
		# Un click responde directamente.
		b.pressed.connect(_on_option_pressed.bind(i))


func _on_option_focused(index: int) -> void:
	if not running:
		return
	selected_index = index
	_update_focus(false)


func _on_option_hovered(index: int) -> void:
	# En desktop, al pasar el mouse también marcamos la opción.
	if not running:
		return
	selected_index = index
	_update_focus(false)


func _on_option_pressed(index: int) -> void:
	if not running:
		return
	selected_index = index
	_update_focus(false)
	var ans: int = int(current_question.get("answer_index", 0))
	_emit_answer(selected_index == ans)


var sea_facts := [
	"El océano cubre más del 70% del planeta.",
	"Más del 50% del oxígeno que respiramos lo produce el océano (principalmente el fitoplancton).",
	"Más del 80% del océano aún no ha sido explorado.",
	"El punto más profundo del océano es la Fosa de las Marianas.",
	"Los corales son animales, no plantas.",
	"Los arrecifes de coral albergan una gran parte de la biodiversidad marina.",
	"Una bolsa plástica puede tardar décadas en degradarse y afectar a tortugas y aves marinas.",
	"Los microplásticos ya se encuentran en muchas zonas del océano y pueden entrar a la cadena alimenticia.",
	"Las praderas marinas ayudan a capturar carbono y protegen las costas de la erosión.",
	"Los manglares funcionan como ‘guarderías’ para muchas especies y reducen el impacto de las tormentas.",
	"Las medusas existen desde hace más de 500 millones de años.",
	"Un solo litro de aceite puede contaminar miles de litros de agua.",
	"Las ballenas ayudan a mantener el equilibrio del ecosistema marino y a reciclar nutrientes.",
	"Las redes abandonadas (redes fantasma) siguen atrapando animales durante años.",
	"Reciclar aluminio ahorra mucha energía comparado con producirlo desde cero.",
	"Evitar pajillas y plásticos de un solo uso reduce la basura que llega al mar.",
	"Los océanos regulan el clima del planeta al transportar calor con las corrientes.",
	"Los delfines duermen ‘por turnos’: una parte del cerebro descansa mientras la otra se mantiene alerta.",
	"Las estrellas de mar pueden regenerar partes de su cuerpo.",
	"Pequeñas acciones (reducir, reutilizar, reciclar) suman para cuidar el océano.",
	"El océano contiene cerca del 97% del agua de la Tierra.",
	"El sonido viaja más rápido en el agua que en el aire.",
	"Los caballitos de mar machos son los que llevan los huevos hasta que nacen.",
	"Las tortugas marinas pueden orientarse usando el campo magnético de la Tierra.",
	"El plancton es la base de muchas cadenas alimenticias marinas.",
	"El agua más fría y salada se hunde y ayuda a mover corrientes profundas.",
	"Los arrecifes de coral protegen a muchas costas al reducir la fuerza de las olas.",
	"Los plásticos se rompen en pedacitos (microplásticos), pero no desaparecen por completo.",
	"Muchas especies marinas confunden el plástico con comida.",
	"Las algas marinas pueden crecer rápido y servir como hábitat para peces jóvenes.",
	"Los pulpos son muy inteligentes: pueden resolver problemas y usar herramientas simples.",
	"Apagar luces innecesarias y ahorrar energía también ayuda al mar al reducir emisiones.",
	"Elegir botellas reutilizables evita que muchos envases terminen en ríos y océanos.",
	"Las corrientes marinas pueden transportar nutrientes y también basura a grandes distancias."
]

var pending_correct := false
var _sfx_player: AudioStreamPlayer

func _on_continue_pressed():
	get_tree().paused = false
	fact_panel.visible = false
	answered.emit(pending_correct)
	continue_button.grab_focus()

func _setup_audio() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "QuestionSfxPlayer"
	_sfx_player.bus = "Master"
	_sfx_player.volume_db = -5.0
	add_child(_sfx_player)


func _play_feedback_sfx(correct: bool) -> void:
	if _sfx_player == null:
		return
	_sfx_player.stream = SFX_CORRECT if correct else SFX_WRONG
	_sfx_player.play()


func open_question(q: Dictionary, seconds: float = 10.0, subject_name: String = "") -> void:
	current_question = q
	time_left = seconds
	timer_bar.max_value = seconds
	timer_bar.value = seconds
	timer_bar.modulate = Color.WHITE
	fact_panel.visible = false
	running = true
	visible = true
	selected_index = 0

	if subject_name.strip_edges() == "":
		subject_label.text = "Pregunta"
	else:
		subject_label.text = "Materia: %s" % subject_name

	prompt_label.text = str(q.get("prompt",""))
	var choices: Array = q.get("choices", [])
	for i in range(4):
		option_buttons[i].text = str(choices[i]) if i < choices.size() else "-"
		option_buttons[i].disabled = false
		
		option_buttons[i].modulate = Color.WHITE
		option_buttons[i].scale = Vector2(1, 1)
	_update_focus()
	_update_timer()

func close_panel() -> void:
	running = false
	visible = false

func _process(dt):
	if not running: return
	time_left -= dt
	_update_timer()
	if time_left <= 0 and running:
		_emit_answer(false)

func _unhandled_input(event):
	if not running: return

	if event.is_action_pressed("ui_right"):
		if selected_index % 2 == 0:
			selected_index += 1
		_update_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		if selected_index % 2 == 1:
			selected_index -= 1
		_update_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		selected_index = (selected_index + 2) % 4
		_update_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up"):
		selected_index = (selected_index - 2 + 4) % 4
		_update_focus()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("fish"): # confirmar con el mismo botón
		var ans = int(current_question.get("answer_index", 0))
		_emit_answer(selected_index == ans)
		get_viewport().set_input_as_handled()


func _emit_answer(correct: bool) -> void:
	if not running:
		return
	
	running = false
	pending_correct = correct
	_play_feedback_sfx(correct)

	var correct_index = int(current_question.get("answer_index", 0))
	
	
	# Desactivar botones y colorear
	for i in range(4):
		option_buttons[i].disabled = true
		
		if i == correct_index:
			option_buttons[i].modulate = Color(0.2, 1.0, 0.2)
			option_buttons[i].scale = Vector2(1.2, 1.2)
		elif i == selected_index and not correct:
			option_buttons[i].modulate = Color(1.0, 0.2, 0.2)
	
	# Esperar para que se vea el efecto verde/rojo
	#await get_tree().create_timer(1.0).timeout
	await get_tree().create_timer(1.0, true).timeout
	
	# Elegir dato aleatorio evitando repetir el anterior
	var random_index := 0
	if sea_facts.size() <= 1:
		random_index = 0
	else:
		random_index = randi() % sea_facts.size()
		var guard := 0
		while random_index == last_fact_index and guard < 10:
			random_index = randi() % sea_facts.size()
			guard += 1
	last_fact_index = random_index
	var random_fact = sea_facts[random_index]
	
	fact_label.text = random_fact
	
	fact_panel.visible = true
	get_tree().paused = true
	continue_button.grab_focus()

func _update_focus(grab: bool = true) -> void:
	for i in range(4):
		option_buttons[i].modulate = Color.WHITE
		option_buttons[i].add_theme_font_size_override("font_size", 20)

	var btn: Button = option_buttons[selected_index]
	btn.add_theme_font_size_override("font_size", 26) # más grande

	if grab:
		btn.grab_focus()


func _update_timer():
	timer_bar.value = max(time_left, 0.0)
	
	if time_left < 3: 
		timer_bar.modulate = Color(1, 0.3, 0.3)
