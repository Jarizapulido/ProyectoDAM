# Gestiona qué dispositivo (teclado o mando) controla a cada jugador.
# Crea acciones "j1_saltar", "j2_saltar"... y les asigna eventos según el dispositivo elegido.
extends Node

const MAX_JUGADORES := 4
const ZONA_MUERTA := 0.25
const ACCIONES := [
	"mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo",
	"saltar", "dash", "ataque_ligero","ataque_pesado", "defensa"
]

const TECLAS := {
	"mover_izquierda": [KEY_A, KEY_LEFT],
	"mover_derecha": [KEY_D, KEY_RIGHT],
	"mover_arriba": [KEY_W, KEY_UP],
	"mover_abajo": [KEY_S, KEY_DOWN],
	"saltar": [KEY_SPACE],
	"dash": [KEY_X],
	"ataque_ligero": [KEY_J],
	"ataque_pesado": [KEY_K],
	"defensa": [KEY_L],
}

const BOTONES_MANDO := {
	"mover_izquierda": JOY_BUTTON_DPAD_LEFT,
	"mover_derecha": JOY_BUTTON_DPAD_RIGHT,
	"mover_arriba": JOY_BUTTON_DPAD_UP,
	"mover_abajo": JOY_BUTTON_DPAD_DOWN,
	"saltar": JOY_BUTTON_A,
	"dash": JOY_BUTTON_B,
	"ataque_ligero": JOY_BUTTON_X,
	"ataque_pesado": JOY_BUTTON_Y,
	"defensa": JOY_BUTTON_LEFT_SHOULDER,
}

## jugador (1..4) -> {"tipo": "teclado" | "mando", "dispositivo": int}
var asignaciones: Dictionary = {}


func _ready() -> void:
	for jugador in range(1, MAX_JUGADORES + 1):
		for accion in ACCIONES:
			InputMap.add_action(_nombre(jugador, accion), ZONA_MUERTA)
	# Valores por defecto para poder probar escenas sueltas sin pasar por el menú.
	asignar_teclado(1)
	var mandos := Input.get_connected_joypads()
	if not mandos.is_empty():
		asignar_mando(2, mandos[0])


func _nombre(jugador: int, accion: String) -> String:
	return "j%d_%s" % [jugador, accion]


## Quita cualquier asignación (úsalo al entrar en la pantalla de selección).
func reiniciar() -> void:
	for jugador in range(1, MAX_JUGADORES + 1):
		liberar(jugador)


func liberar(jugador: int) -> void:
	for accion in ACCIONES:
		InputMap.action_erase_events(_nombre(jugador, accion))
	asignaciones.erase(jugador)


func dispositivo_en_uso(tipo: String, dispositivo: int = 0) -> bool:
	for datos in asignaciones.values():
		if datos.tipo == tipo and (tipo == "teclado" or datos.dispositivo == dispositivo):
			return true
	return false


func asignar_teclado(jugador: int) -> void:
	liberar(jugador)
	for accion in ACCIONES:
		for tecla in TECLAS[accion]:
			var evento := InputEventKey.new()
			evento.physical_keycode = tecla
			InputMap.action_add_event(_nombre(jugador, accion), evento)
	asignaciones[jugador] = {"tipo": "teclado", "dispositivo": 0}


func asignar_mando(jugador: int, dispositivo: int) -> void:
	liberar(jugador)
	# Stick izquierdo para moverse.
	_añadir_eje(jugador, "mover_izquierda", dispositivo, JOY_AXIS_LEFT_X, -1.0)
	_añadir_eje(jugador, "mover_derecha", dispositivo, JOY_AXIS_LEFT_X, 1.0)
	_añadir_eje(jugador, "mover_arriba", dispositivo, JOY_AXIS_LEFT_Y, -1.0)
	_añadir_eje(jugador, "mover_abajo", dispositivo, JOY_AXIS_LEFT_Y, 1.0)
	# Botones (incluida la cruceta).
	for accion in BOTONES_MANDO:
		var evento := InputEventJoypadButton.new()
		evento.device = dispositivo
		evento.button_index = BOTONES_MANDO[accion]
		InputMap.action_add_event(_nombre(jugador, accion), evento)
	asignaciones[jugador] = {"tipo": "mando", "dispositivo": dispositivo}


func _añadir_eje(jugador: int, accion: String, dispositivo: int, eje: JoyAxis, valor: float) -> void:
	var evento := InputEventJoypadMotion.new()
	evento.device = dispositivo
	evento.axis = eje
	evento.axis_value = valor
	InputMap.action_add_event(_nombre(jugador, accion), evento)
