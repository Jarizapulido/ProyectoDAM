# Vida y postura de un personaje. Emite señales para que la UI y el jugador reaccionen.
class_name Estadisticas
extends Node

signal vida_cambiada(actual: float, maxima: float)
signal postura_cambiada(actual: float, maxima: float)
signal derrotado
signal postura_rota

@export var vida_maxima := 100.0
@export var postura_maxima := 100.0

var vida := vida_maxima
var postura := postura_maxima


func _ready() -> void:
	vida = vida_maxima
	postura = postura_maxima

func _nombre() -> String:
	return get_parent().get_parent().name

## Devuelve true si el daño ha matado al personaje.
func recibir_dano(cantidad: float) -> bool:
	vida = maxf(vida - cantidad, 0.0)
	print(_nombre(), " recibe daño. Vida: ", vida)
	vida_cambiada.emit(vida, vida_maxima)
	if vida <= 0.0:
		print(_nombre(), " ha sido derrotado")
		derrotado.emit()
		return true
	return false


## Devuelve true si la postura se ha roto; en ese caso se rellena sola.
func recibir_dano_postura(cantidad: float) -> bool:
	postura = maxf(postura - cantidad, 0.0)
	print(_nombre(), " postura: ", postura)
	postura_cambiada.emit(postura, postura_maxima)
	if postura <= 0.0:
		print(_nombre(), " ha roto su postura")
		postura_rota.emit()
		postura = postura_maxima
		postura_cambiada.emit(postura, postura_maxima)
		return true
	return false


func curar(cantidad: float) -> void:
	vida = minf(vida + cantidad, vida_maxima)
	vida_cambiada.emit(vida, vida_maxima)
	
	
func restaurar() -> void:
	vida = vida_maxima
	postura = postura_maxima
	vida_cambiada.emit(vida, vida_maxima)
	postura_cambiada.emit(postura, postura_maxima)
