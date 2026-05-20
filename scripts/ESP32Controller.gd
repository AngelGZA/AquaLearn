extends Node

var esp32_url = "http://192.168.100.63/joystick"
var http : HTTPRequest

func _ready():
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_request_completed)
	hacer_peticion()

func hacer_peticion():
	http.request(esp32_url)

func _on_request_completed(result, response_code, headers, body):
	if response_code == 200:
		var data = JSON.parse_string(body.get_string_from_utf8())
		if data:
			actualizar_input(data)
	await get_tree().create_timer(0.05).timeout #modificar el timer para que intente jalar un poco más rápido pero no che
	hacer_peticion()
	#print("Respuesta recibida")
	#print(body.get_string_from_utf8())

func actualizar_input(data): 
	manejar_boton("ui_up", data["up"])
	manejar_boton("ui_down", data["down"])
	manejar_boton("ui_left", data["left"])
	manejar_boton("ui_right", data["right"])
	manejar_boton("fish", data["btn"])

var estados_previos := {}

func manejar_boton(accion, valor): 
	#Detectar solo cuando cambia el estado 
	var presionado = (valor == 1)
	
	if estados_previos.get(accion, false) == presionado: 
		return
	
	estados_previos[accion] = presionado
	print("Acción:", accion, " | Presionado:", presionado)
	
	var keycode = 0
	
	match accion: 
		"ui_up": 
			keycode = KEY_UP
		"ui_down": 
			keycode = KEY_DOWN
		"ui_left": 
			keycode = KEY_LEFT
		"ui_right": 
			keycode = KEY_RIGHT
		"fish": 
			keycode = KEY_SPACE 
	
	if keycode == 0: 
		return
	
	var evento = InputEventKey.new()
	evento.keycode = keycode
	evento.physical_keycode = keycode
	evento.pressed = presionado
	
	Input.parse_input_event(evento)
	
