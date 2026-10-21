extends CharacterBody2D

enum Estado { QUIETO, ANDANDO, CORRIDA_INICIO, CORRIDA, CORRIDA_FIN, TRANSICION, SALTO, CAIDA, ATERRIZAJE }

@export_group("Movimiento")
@export var velocidad: float = 220.0
@export var aceleracion: float = 2500.0
@export var frenado: float = 3000.0
@export var gravedad: float = 1500.0
@export var velocidad_max_caida: float = 900.0
@export var fuerza_salto: float = -520.0

@export_group("Animación")
@export var mirando_derecha: bool = true

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _estado: Estado = Estado.QUIETO


func _ready() -> void:
	sprite.animation_finished.connect(_al_terminar_animacion)


func _physics_process(delta: float) -> void:
	_mover(delta)
	_animar()


func _mover(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)

	if Input.is_action_just_pressed("saltar") and is_on_floor() and _estado != Estado.TRANSICION:
		_cambiar_estado(Estado.TRANSICION)

	var direccion := Input.get_axis("mover_izquierda", "mover_derecha")
	if direccion != 0.0:
		velocity.x = move_toward(velocity.x, direccion * velocidad, aceleracion * delta)
		sprite.flip_h = (direccion > 0.0) != mirando_derecha
	else:
		velocity.x = move_toward(velocity.x, 0.0, frenado * delta)

	move_and_slide()


func _animar() -> void:
	var moviendo := absf(velocity.x) > 10.0
	var quiere_correr := moviendo and Input.is_action_pressed("correr")

	match _estado:
		Estado.QUIETO:
			if quiere_correr:
				_cambiar_estado(Estado.CORRIDA_INICIO)
			elif moviendo:
				_cambiar_estado(Estado.ANDANDO)
			else:
				_reproducir("idle")
		Estado.ANDANDO:
			if quiere_correr:
				_cambiar_estado(Estado.CORRIDA_INICIO)
			elif not moviendo:
				_cambiar_estado(Estado.QUIETO)
			else:
				_reproducir("walk")
		Estado.CORRIDA_INICIO:
			if not quiere_correr:
				_cambiar_estado(Estado.CORRIDA_FIN)
		Estado.CORRIDA:
			if not quiere_correr:
				_cambiar_estado(Estado.CORRIDA_FIN)
			else:
				_reproducir("run_loop")
		Estado.CORRIDA_FIN:
			if quiere_correr:
				_cambiar_estado(Estado.CORRIDA)
		Estado.TRANSICION:
			pass
		Estado.SALTO:
			if velocity.y > 0.0:
				_cambiar_estado(Estado.CAIDA)
		Estado.CAIDA:
			if is_on_floor():
				_cambiar_estado(Estado.ATERRIZAJE)
		Estado.ATERRIZAJE:
			pass

	if _estado in [Estado.QUIETO, Estado.ANDANDO, Estado.CORRIDA_INICIO, Estado.CORRIDA, Estado.CORRIDA_FIN]:
		if not is_on_floor():
			_cambiar_estado(Estado.CAIDA)


func _al_terminar_animacion() -> void:
	match _estado:
		Estado.CORRIDA_INICIO:
			_cambiar_estado(Estado.CORRIDA)
		Estado.CORRIDA_FIN:
			_estado_en_suelo()
		Estado.TRANSICION:
			velocity.y = fuerza_salto
			_cambiar_estado(Estado.SALTO)
		Estado.ATERRIZAJE:
			_estado_en_suelo()


func _estado_en_suelo() -> void:
	if absf(velocity.x) > 10.0:
		if Input.is_action_pressed("correr"):
			_cambiar_estado(Estado.CORRIDA_INICIO)
		else:
			_cambiar_estado(Estado.ANDANDO)
	else:
		_cambiar_estado(Estado.QUIETO)


func _cambiar_estado(nuevo: Estado) -> void:
	if _estado == nuevo:
		return
	_estado = nuevo
	match _estado:
		Estado.QUIETO:
			_reproducir("idle")
		Estado.ANDANDO:
			_reproducir("walk")
		Estado.CORRIDA_INICIO:
			_reproducir("run_start")
		Estado.CORRIDA:
			_reproducir("run_loop")
		Estado.CORRIDA_FIN:
			_reproducir("run_end")
		Estado.TRANSICION:
			_reproducir("air_transition")
		Estado.SALTO:
			_reproducir("air_jump")
		Estado.CAIDA:
			_reproducir("air_fall")
		Estado.ATERRIZAJE:
			_reproducir("air_landing")


func _reproducir(nombre: String) -> void:
	if sprite.animation != nombre:
		sprite.play(nombre)
