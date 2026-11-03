# Efecto visual de un solo uso. Se elimina automáticamente al terminar su animación.
extends AnimatedSprite2D


func _ready() -> void:
	animation_finished.connect(_al_terminar_animacion)


## Reproduce una animación del recurso VFXPersonaje.tres.
func reproducir(nombre: String, espejado: bool = false) -> void:
	if sprite_frames == null or not sprite_frames.has_animation(nombre):
		queue_free()
		return
	flip_h = espejado
	play(nombre)


func _al_terminar_animacion() -> void:
	queue_free()
