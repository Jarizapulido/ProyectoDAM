# Controlador de plataformas 2D. El script está en el CharacterBody2D del personaje.
# Cada estado representa una acción que necesita conservar su animación o su física.
# Secciones: configuración, ciclo principal, movimiento, combate, presentación y controles.
extends CharacterBody2D
# Asi uso las estaidsticas del script y queda mas ordenado
@onready var estadisticas: Estadisticas = $Estadisticas
@onready var hurtbox: Area2D = $Hurtbox

## Estados de movimiento y animaciones de transición.
enum Estado {
	# Movimiento terrestre y sus transiciones.
	QUIETO, ANDANDO, CORRIDA_INICIO, CORRIDA, CORRIDA_FIN,
	# Estados del salto y del aterrizaje.
	TRANSICION, SALTO, CAIDA, ATERRIZAJE,
	# Agacharse, deslizarse y volver a ponerse de pie.
	AGACHAR, AGACHADO, LEVANTAR, DESLIZAR_INICIO, DESLIZAR, DESLIZAR_FIN,
	# Esquiva con animación de una sola ejecución.
	ESQUIVA,
	# Escaleras, agarre temporal en paredes y subida progresiva de plataformas.
	ESCALANDO_ESCALERA, SALIR_ESCALERA, AGARRADO_PARED, DESLIZANDO_PARED,
	TREPANDO_CORNISA,
	# Combate
	ATACANDO, CARGANDO_PESADO, ATACANDO_PESADO, GOLPEADO, MUERTO, DEFENDIENDO
}

## Valores editables desde el Inspector para ajustar la respuesta del personaje.
@export_group("Movimiento")
## Velocidad al caminar en el suelo.
@export var velocidad_andar: float = 220.0
## Velocidad máxima al correr con entrada completa.
@export var velocidad_correr: float = 360.0
## Qué tan rápido acelera el movimiento en el suelo.
@export var aceleracion: float = 2500.0
## Qué tan rápido frena cuando se sueltan las teclas de movimiento.
@export var frenado: float = 3000.0
## Aceleración horizontal menor para tener control en el aire.
@export var aceleracion_aerea: float = 1350.0
## Gravedad de la escena en unidades de Godot por segundo al cuadrado.
@export var gravedad: float = 1550.0
## Límite de velocidad al caer para que una caída no acelere sin límite.
@export var velocidad_max_caida: float = 1000.0
## Impulso vertical del salto; los valores negativos apuntan hacia arriba en 2D.
@export var fuerza_salto: float = -530.0
## Ventana para saltar justo después de abandonar una plataforma.
@export var tiempo_coyote: float = 0.12
## Tiempo durante el que se recuerda un salto pulsado antes de tocar el suelo.
@export var tiempo_buffer_salto: float = 0.14
## Velocidad vertical mínima que queda al soltar pronto el botón de salto.
@export var altura_salto_corto: float = -190.0
## Distancia vertical desde el inicio antes de reaparecer si se cae del nivel.
@export var distancia_reaparicion: float = 320.0

# Referencias a nodos usados por combate.
@onready var hitbox_ataque: Area2D = $HitboxAtaque
@onready var colision_hitbox_ataque: CollisionShape2D = $HitboxAtaque/CollisionShape2D


@export_group("Combate")
@export var dano_ligero := 10.0
@export var dano_pesado := 20.0
@export var duracion_ventana_parry := 0.18
@export var postura_por_bloqueo_ligero := 15.0
@export var postura_por_parry_ligero := 25.0
@export var postura_por_bloqueo_pesado := 30.0
@export var postura_por_parry_pesado := 45.0
## Velocidad horizontal con la que se empuja al jugador al recibir un golpe.
@export var empuje_golpe := 140.0
## Empuje al recibir un golpe pesado.
@export var empuje_golpe_pesado := 200.0
## Segundos que pasan tras acabar la animación de muerte antes de reaparecer.
@export var tiempo_reaparicion := 3

@export_subgroup("Combo ligero")
@export var duracion_preparacion_ligero := 0.25
@export var duracion_ventana_ligero := 0.12
## Golpes máximos que se pueden encadenar.
@export_range(1, 4) var pasos_combo_ligero: int = 4
## Punto de la animación (0-1) desde el que se permite encadenar.
@export_range(0.3, 0.95, 0.05) var fraccion_cancelacion := 0.6

@export_subgroup("Ataque pesado")
## Tiempo extra (después de completar la animación de carga) para alcanzar el daño máximo.
@export_range(0.0, 3.0, 0.1) var tiempo_carga_extra_maximo := 1.0
## Multiplicador de daño al llegar a la carga máxima (1.5 = 50% más de daño).
@export_range(1.0, 3.0, 0.1) var multiplicador_carga_maxima := 1.5

@export_subgroup("Parry")
## Frames (0-indexados) de block_start en los que el parry es válido.
## block_start tiene 3 frames: 0, 1 y 2.
@export_range(0, 2) var frame_inicio_parry: int = 0
@export_range(0, 2) var frame_fin_parry: int = 2
@export_range(1.0, 5.0, 0.1) var velocidad_destello_parry := 3.0

## Multiplicador de velocidad para las transiciones block_start y block_end.
## 2.0 = el doble de rápido. Afecta también a la duración real de la ventana.
@export_range(1.0, 4.0, 0.1) var velocidad_transicion_defensa := 1.0

enum EstadoDefensa {
	SIN_DEFENSA,
	PARRY,
	BLOQUEO
}

var estado_defensa := EstadoDefensa.SIN_DEFENSA
var tiempo_parry := 0.0

@export_group("Movimientos especiales")
## Velocidad inicial del deslizamiento en el suelo.
@export var velocidad_deslizamiento: float = 450.0
## Cuánto pierde velocidad el personaje mientras se desliza.
@export var friccion_deslizamiento: float = 1050.0
## El slide dura al menos este tiempo aunque se suelte abajo antes.
@export var duracion_minima_deslizamiento: float = 0.2
## Velocidad vertical al subir o bajar por una zona de escalera.
@export var velocidad_escalera: float = 190.0
## Velocidad máxima de deslizamiento automático por una pared.
@export var velocidad_deslizar_pared: float = 150.0
## Fuerza horizontal del salto que se hace desde una pared.
@export var impulso_salto_pared_x: float = 260.0
## Tiempo que el personaje puede quedarse agarrado antes de resbalar.
@export var tiempo_agarre_pared: float = 0.24
## Pequeña presión contra el muro para conservar el contacto físico.
@export var fuerza_agarre_pared: float = 18.0
## Distancia vertical máxima al punto de llegada para activar la subida automática.
@export var margen_vertical_cornisa: float = 42.0
## Multiplicador de velocidad de la subida y de su animación.
@export_range(0.5, 3.0, 0.1) var velocidad_trepada_cornisa: float = 2.0

@export_group("Animación")
## Orientación de la hoja de sprites original antes de reflejarla.
@export var mirando_derecha: bool = true

@export_group("Controles")
## Número de jugador (1-4). Sus acciones son "j1_saltar", "j2_saltar"...
@export_range(1, 4) var numero_jugador: int = 1

# Referencias a los nodos usados por el controlador.
@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var colision: CollisionShape2D = $CollisionShape2D
@onready var forma_capsula: CapsuleShape2D = colision.shape as CapsuleShape2D
@onready var detector_escalera: Area2D = $DetectorEscalera

# Escena genérica de efectos visuales: se instancia y se libera sola al terminar.
const ESCENA_VFX: PackedScene = preload("res://Scenes/Shared/VFX/VFX.tscn")

# Efectos cortos elegidos para el suelo firme del nivel y los ataques con espada.
const SONIDOS_PISADAS := [
	preload("res://Assets/Sonidos/02_footsteps/concrete_48kHz_16bit_0.11s_01_s12.wav"),
	preload("res://Assets/Sonidos/02_footsteps/concrete_48kHz_16bit_0.11s_02_s12.wav"),
	preload("res://Assets/Sonidos/02_footsteps/concrete_48kHz_16bit_0.11s_03_s12.wav"),
	preload("res://Assets/Sonidos/02_footsteps/concrete_48kHz_16bit_0.11s_04_s12.wav"),
]
const SONIDOS_ATAQUE_LIGERO := [
	preload("res://Assets/Sonidos/04_combat_melee/swing_48kHz_16bit_0.14s_05_s35.wav"),
	preload("res://Assets/Sonidos/04_combat_melee/swing_48kHz_16bit_0.15s_04_s35.wav"),
	preload("res://Assets/Sonidos/04_combat_melee/swing_48kHz_16bit_0.22s_06_s35.wav"),
	preload("res://Assets/Sonidos/04_combat_melee/woosh_1_48kHz_16bit_0.21s_01_s29.wav"),
]
const SONIDOS_PARRY := [
	preload("res://Assets/Sonidos/04_combat_melee/sword_clash_48kHz_16bit_0.77s_03_s32.wav"),
	preload("res://Assets/Sonidos/04_combat_melee/sword_clash_48kHz_16bit_1.19s_02_s32.wav"),
	preload("res://Assets/Sonidos/04_combat_melee/sword_clash_48kHz_16bit_1.31s_01_s32.wav"),
]
const SONIDOS_BLOQUEO_LIGERO := [
	preload("res://Assets/Sonidos/10_impacts_materials/impact_metal_light_48kHz_16bit_0.24s_03_s12.wav"),
	preload("res://Assets/Sonidos/10_impacts_materials/impact_metal_light_48kHz_16bit_0.25s_02_s12.wav"),
	preload("res://Assets/Sonidos/10_impacts_materials/impact_metal_light_48kHz_16bit_0.35s_01_s12.wav"),
]
const SONIDOS_GOLPE_CORPORAL := [
	preload("res://Assets/Sonidos/10_impacts_materials/impact_meat_48kHz_16bit_0.5s_01_s44.wav"),
	preload("res://Assets/Sonidos/10_impacts_materials/impact_meat_48kHz_16bit_0.5s_02_s44.wav"),
]
const SONIDO_ATERRIZAJE: AudioStream = preload("res://Assets/Sonidos/03_movement_cloth_gear/jump_land_48kHz_16bit_0.41s_01_s21.wav")
const SONIDO_ESQUIVA: AudioStream = preload("res://Assets/Sonidos/04_combat_melee/qubodup_megaswosh2_48kHz_16bit_0.59s_01_s64.wav")
const SONIDO_CARGA: AudioStream = preload("res://Assets/Sonidos/01_ui_interface/sfx_sounds_powerup1_48kHz_16bit_0.84s_01_s30.wav")
const SONIDO_ATAQUE_PESADO: AudioStream = preload("res://Assets/Sonidos/04_combat_melee/sword_2_48kHz_16bit_0.34s_01_s29.wav")
const SONIDO_BLOQUEO_PESADO: AudioStream = preload("res://Assets/Sonidos/10_impacts_materials/impact_metal_48kHz_16bit_0.48s_01_s44.wav")

# La cápsula conserva el mismo borde inferior al cambiar entre altura normal y agachado.
const ALTURA_COLISION_NORMAL := 62.0
const ALTURA_COLISION_AGACHADO := 40.0
# Radio horizontal aproximado de la cápsula; también se usa para colocar al personaje en cornisas.
const RADIO_COLISION := 11.0
# Intensidad mínima del stick para mantener el modificador de carrera.
const UMBRAL_CARRERA_MANDO := 0.75
# Los grupos de escena distinguen plataformas que se sobrepasan de paredes que se escalan a saltos.
const GRUPO_PLATAFORMAS_HORIZONTALES: StringName = &"plataformas_horizontales"
const GRUPO_PAREDES_VERTICALES: StringName = &"paredes_verticales"

# Estado interno: temporizadores y disponibilidad de movimiento.
var _estado: Estado = Estado.QUIETO # Animación y reglas físicas que se ejecutan ahora.
var _tiempo_coyote := 0.0 # Tiempo breve para saltar después de salir del borde.
var _buffer_salto := 0.0 # Salto recordado hasta que pueda ejecutarse.
var _tiempo_bloqueo_pared := 0.0 # Evita pegarse otra vez justo después de impulsarse.
var _tiempo_agarre_pared := 0.0 # Cuenta atrás hasta empezar a resbalar.


# Direcciones y disponibilidad de movimientos que se reinician al aterrizar.
var _direccion_esquiva := 1.0 # Dirección fija durante la esquiva.
var _esquiva_disponible := true # Solo hay una esquiva aérea antes de aterrizar.
var _tiempo_deslizamiento := 0.0 # Duración actual del slide.
var _estaba_en_suelo := false # Permite detectar el instante del aterrizaje.

# Estado interno: subida de cornisas.
var _objetivo_cornisa := Vector2.ZERO # Posición final sobre la plataforma.
var _inicio_subida_cornisa := Vector2.ZERO # Posición desde la que empieza a trepar.
var _progreso_subida_cornisa := 0.0 # Progreso de la subida entre 0 y 1.
var _duracion_subida_cornisa := 0.5 # Duración de la animación ledgegrab_climb.

# Estado interno: contacto con paredes y punto de reaparición.
var _normal_pared_actual := Vector2.ZERO # Normal de la última pared tocada.
var _posicion_inicial := Vector2.ZERO # Punto al que reaparece si cae fuera del nivel.

# Estado interno: efectos visuales y entradas muestreadas.
var _vfx_pared = null
var _entrada_anterior: Dictionary = {}
var _entrada_actual: Dictionary = {}
var _audio_movimiento: AudioStreamPlayer2D
var _audio_ataque: AudioStreamPlayer2D
var _audio_impacto: AudioStreamPlayer2D

# Estado interno: combate y objetivos alcanzados por el ataque actual.
var objetivos_golpeados: Array[Area2D] = []
var combo_paso := 0
var ataque_buffereado := false
var en_recuperacion := false
# Estado interno: ataque pesado.
var cargando_pesado := false
var carga_completa := false
var tiempo_carga_extra := 0.0
var nivel_carga := 0.0
var ataque_actual_pesado := false
# Referencia al VFX de carga activo.
var _vfx_carga = null

## Frames (0-indexados) en los que cada golpe está activo.
var frame_inicio_impacto := [5, 3, 3, 3]
## Frames (0-indexados) después de los cuales se desactiva la hitbox.
var frame_fin_impacto := [6, 5, 5, 5]


##################################################
#### CICLO DE VIDA Y BUCLE PRINCIPAL          ####
##################################################
## Conecta la señal de animación, ajusta ciclos exportados como one-shot y guarda el punto inicial.
func _ready() -> void:
	_audio_movimiento = _crear_reproductor_audio("AudioMovimiento")
	_audio_ataque = _crear_reproductor_audio("AudioAtaque")
	_audio_impacto = _crear_reproductor_audio("AudioImpacto")
	# La escena comparte por defecto el recurso CapsuleShape2D entre sus instancias.
	# Cada personaje necesita su propia copia porque la altura cambia al agacharse.
	if forma_capsula != null:
		forma_capsula = forma_capsula.duplicate() as CapsuleShape2D
		colision.shape = forma_capsula
	_actualizar_entradas()
	sprite.animation_finished.connect(_al_terminar_animacion)
	# Estas hojas son ciclos de movimiento aunque se exportaron como animaciones puntuales.
	for animacion in ["ladderclimb_upwardclimb", "ladderclimb_downslide"]:
		if sprite.sprite_frames.has_animation(animacion):
			sprite.sprite_frames.set_animation_loop(animacion, true)
	_estaba_en_suelo = is_on_floor()
	_posicion_inicial = global_position


## Actualiza timers, atiende primero los estados exclusivos y después mueve suelo/aire.
func _physics_process(delta: float) -> void:
	_actualizar_entradas()
	
	if _estado != Estado.MUERTO and global_position.y > _posicion_inicial.y + distancia_reaparicion:
		reaparecer(_posicion_inicial)
		return
	
	if _estado in [Estado.GOLPEADO, Estado.MUERTO]:
		velocity.x = move_toward(velocity.x, 0.0, frenado * delta)
		if not is_on_floor():
			velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)
		move_and_slide()
		return
			
	_tiempo_bloqueo_pared = maxf(_tiempo_bloqueo_pared - delta, 0.0)
	var direccion := _eje("mover_izquierda", "mover_derecha")
	var vertical := _eje("mover_arriba", "mover_abajo")
	if absf(direccion) > 0.05 and _estado != Estado.TREPANDO_CORNISA:
		_mirar(direccion)
	# La preparación da tiempo al rival para reaccionar antes de que exista impacto.
	if _accion_just_pulsada("ataque_ligero"):
		_iniciar_o_encadenar_ataque()
	
	if _accion_just_pulsada("ataque_pesado") and _estado != Estado.ATACANDO and _estado != Estado.CARGANDO_PESADO and _estado != Estado.ATACANDO_PESADO and is_on_floor():
		_iniciar_carga_pesado()
	if _accion_just_soltada("ataque_pesado") and cargando_pesado:
		if carga_completa:
			# La animación ya terminó: soltar = atacar.
			_soltar_carga_pesado()
		else:
			# Se soltó antes del final: se cancela.
			_cancelar_carga_pesado()
	if cargando_pesado and carga_completa and tiempo_carga_extra >= tiempo_carga_extra_maximo:
		# Se alcanzó el daño máximo: se lanza automáticamente.
		_soltar_carga_pesado()
	
		# start/end son transiciones; la ventana de parry vive en block_block.
	if _accion_just_pulsada("defensa") and _puede_defenderse():
		_iniciar_defensa()

	# Soltar en cualquier momento inicia la transición de bajada.
	if not _accion_pulsada("defensa") and estado_defensa != EstadoDefensa.SIN_DEFENSA:
		_terminar_defensa()

	# Perder el suelo cancela la guardia.
	if _estado == Estado.DEFENDIENDO and not is_on_floor():
		_terminar_defensa()

	# El buffer permite que un salto pulsado un poco antes del aterrizaje no se pierda.
	if _accion_just_pulsada("saltar"):
		_buffer_salto = tiempo_buffer_salto
	else:
		_buffer_salto = maxf(_buffer_salto - delta, 0.0)

	# Coyote time y esquiva se recuperan al estar de nuevo en el suelo.
	if is_on_floor():
		_tiempo_coyote = tiempo_coyote
		if _estado != Estado.ESQUIVA:
			_esquiva_disponible = true
	else:
		_tiempo_coyote = maxf(_tiempo_coyote - delta, 0.0)

	if _accion_just_soltada("saltar") and velocity.y < altura_salto_corto:
		velocity.y = altura_salto_corto

	# Algunos estados controlan posición y velocidad por completo; salen antes del movimiento normal.
	if _estado == Estado.TREPANDO_CORNISA:
		# La animación y el desplazamiento del cuerpo avanzan a la vez.
		_procesar_subida_cornisa(delta)
		move_and_slide()
		return
	if _estado == Estado.SALIR_ESCALERA:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if _estado == Estado.ESCALANDO_ESCALERA:
		_procesar_escalera(vertical)
		move_and_slide()
		_revisar_salida_escalera(vertical)
		return
	if _estado == Estado.AGARRADO_PARED:
		_procesar_agarre_pared(delta)
		move_and_slide()
		_resolver_pared_especial()
		return
	if _estado == Estado.DESLIZANDO_PARED:
		_procesar_deslizamiento_pared(delta)
		move_and_slide()
		_resolver_pared_especial()
		return
	if _estado == Estado.CARGANDO_PESADO:
		_procesar_carga_pesado(delta)
		move_and_slide()
		return
	if _estado == Estado.ATACANDO_PESADO:
		move_and_slide()
		return
	if _estado == Estado.ESQUIVA:
		_procesar_esquiva(delta, direccion)
		move_and_slide()
		return

	# Las zonas del grupo "escaleras" se activan con arriba o abajo.
	if _estado != Estado.ATACANDO and _intentar_entrar_escalera(vertical):
		move_and_slide()
		return

	if _accion_just_pulsada("dash") and _esquiva_disponible and _estado != Estado.ATACANDO and _estado not in [Estado.AGACHAR, Estado.AGACHADO, Estado.LEVANTAR, Estado.DESLIZAR_INICIO, Estado.DESLIZAR, Estado.DESLIZAR_FIN]:
		_iniciar_esquiva(direccion)
		move_and_slide()
		return

	# El salto normal solo se consume desde el suelo o dentro de la ventana de coyote.
	if _buffer_salto > 0.0 and _estado != Estado.ATACANDO and (is_on_floor() or _tiempo_coyote > 0.0):
		_iniciar_salto()

	if _estado == Estado.DEFENDIENDO:
		velocity.x = 0.0
	elif _estado in [Estado.DESLIZAR_INICIO, Estado.DESLIZAR]:
		_procesar_deslizamiento(delta)
	elif _estado == Estado.DESLIZAR_FIN:
		velocity.x = move_toward(velocity.x, 0.0, frenado * delta)
		if not is_on_floor():
			velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)
	else:
		_procesar_movimiento_normal(delta, direccion)

	move_and_slide()
	_resolver_contactos()
	_actualizar_animacion(direccion)


##################################################
#### MOVIMIENTO TERRESTRE Y SALTOS            ####
##################################################
## Acelera en suelo/aire y deriva las entradas de abajo a agacharse o deslizarse.
func _procesar_movimiento_normal(delta: float, direccion: float) -> void:
	var quiere_agacharse := _accion_pulsada("mover_abajo") and _estado != Estado.ATACANDO
	if is_on_floor() and quiere_agacharse and _estado not in [Estado.AGACHAR, Estado.AGACHADO, Estado.LEVANTAR]:
		if absf(velocity.x) >= velocidad_andar * 0.72:
			_iniciar_deslizamiento()
		else:
			_poner_colision_agachada()
			_cambiar_estado(Estado.AGACHAR)

	if _estado in [Estado.AGACHAR, Estado.AGACHADO]:
		if not quiere_agacharse and _puede_ponerse_de_pie():
			_cambiar_estado(Estado.LEVANTAR)
		var velocidad_agachado := 92.0 if direccion != 0.0 else 0.0
		velocity.x = move_toward(velocity.x, direccion * velocidad_agachado, aceleracion * delta)
		if not is_on_floor():
			velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)
		return
	if _estado == Estado.LEVANTAR:
		velocity.x = move_toward(velocity.x, direccion * velocidad_andar, aceleracion * delta)
		if not is_on_floor():
			velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)
		return

	# El impulso inicial del salto de pared tiene prioridad durante unos fotogramas.
	# Así la dirección de entrada no lo cancela nada más despegar.
	if _tiempo_bloqueo_pared <= 0.0:
		if direccion != 0.0:
			var velocidad_objetivo := _velocidad_horizontal_objetivo(direccion)
			var aceleracion_actual := aceleracion if is_on_floor() else aceleracion_aerea
			velocity.x = move_toward(velocity.x, velocidad_objetivo, aceleracion_actual * delta)
		else:
			var frenado_actual := frenado if is_on_floor() else frenado * 0.18
			velocity.x = move_toward(velocity.x, 0.0, frenado_actual * delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)


## Escala la velocidad con la inclinación y reserva la carrera para inclinar el stick casi al máximo.
func _velocidad_horizontal_objetivo(direccion: float) -> float:
	var intensidad := absf(direccion)
	var velocidad_objetivo: float
	if intensidad >= UMBRAL_CARRERA_MANDO:
		var progreso_carrera := inverse_lerp(UMBRAL_CARRERA_MANDO, 1.0, intensidad)
		velocidad_objetivo = lerpf(velocidad_andar, velocidad_correr, progreso_carrera)
	else:
		var progreso_andar := intensidad / UMBRAL_CARRERA_MANDO
		velocidad_objetivo = velocidad_andar * progreso_andar
	return signf(direccion) * velocidad_objetivo


## La carrera se activa con una entrada digital completa o al inclinar mucho el stick.
func _quiere_correr(direccion: float) -> bool:
	return absf(direccion) >= UMBRAL_CARRERA_MANDO


## Reduce la velocidad y, si se mantiene abajo, termina directamente en agachado al perder impulso.
func _procesar_deslizamiento(delta: float) -> void:
	_tiempo_deslizamiento += delta
	velocity.x = move_toward(velocity.x, 0.0, friccion_deslizamiento * delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)
		_cambiar_estado(Estado.CAIDA)
		return
	if _tiempo_deslizamiento >= duracion_minima_deslizamiento:
		if _accion_pulsada("mover_abajo"):
			if absf(velocity.x) < 55.0:
				_cambiar_estado(Estado.AGACHADO)
		else:
			_cambiar_estado(Estado.DESLIZAR_FIN)


## Conserva la dirección del movimiento, baja la cápsula y reproduce el inicio del slide.
func _iniciar_deslizamiento() -> void:
	var direccion_deslizamiento := signf(velocity.x) if absf(velocity.x) > 1.0 else (1.0 if mirando_derecha else -1.0)
	velocity.x = direccion_deslizamiento * maxf(absf(velocity.x), velocidad_deslizamiento)
	_tiempo_deslizamiento = 0.0
	_poner_colision_agachada()
	_cambiar_estado(Estado.DESLIZAR_INICIO)


## Salto con velocidad inmediata; la animación de transición se reproduce en paralelo.
func _iniciar_salto() -> void:
	# No permite saltar desde la postura agachada si un techo impide despejar la cápsula.
	if forma_capsula != null and forma_capsula.height < ALTURA_COLISION_NORMAL and not _puede_ponerse_de_pie():
		_buffer_salto = 0.0
		return
	_buffer_salto = 0.0
	_tiempo_coyote = 0.0
	velocity.y = fuerza_salto
	# El polvo se genera con el impulso, no cuando llega el estado SALTO.
	_reproducir_vfx("salto")
	_cambiar_estado(Estado.TRANSICION)


## Impulsa en dirección opuesta a la pared y bloquea un reagarre instantáneo.
func _saltar_de_pared() -> void:
	var normal := _normal_pared_actual
	_buffer_salto = 0.0
	_tiempo_coyote = 0.0
	velocity = Vector2(normal.x * impulso_salto_pared_x, fuerza_salto)
	_tiempo_bloqueo_pared = 0.08
	_esquiva_disponible = true
	_mirar(normal.x)
	_reproducir_vfx("salto_pared")
	_cambiar_estado(Estado.SALTO)


##################################################
#### MOVIMIENTO EN PAREDES                    ####
##################################################
## Mantiene el contacto contra el muro y espera el salto durante una ventana breve.
func _procesar_agarre_pared(delta: float) -> void:
	# El salto tiene prioridad; si no llega, el temporizador libera el agarre.
	if _buffer_salto > 0.0:
		_saltar_de_pared()
		return

	var contacto_vertical := _colision_lateral_en_grupo(GRUPO_PAREDES_VERTICALES)
	if contacto_vertical == null:
		_cambiar_estado(Estado.CAIDA)
		return
	_normal_pared_actual = contacto_vertical.get_normal()

	_orientar_hacia_pared(_normal_pared_actual)
	_tiempo_agarre_pared -= delta
	velocity = Vector2(-_normal_pared_actual.x * fuerza_agarre_pared, 0.0)
	if _tiempo_agarre_pared <= 0.0:
		_cambiar_estado(Estado.DESLIZANDO_PARED)


## Si no hubo salto, deja caer al personaje con una velocidad máxima controlada.
func _procesar_deslizamiento_pared(delta: float) -> void:
	# Al agotarse el agarre, la gravedad limita la caída mientras hay contacto.
	if _buffer_salto > 0.0:
		_saltar_de_pared()
		return

	var contacto_vertical := _colision_lateral_en_grupo(GRUPO_PAREDES_VERTICALES)
	if contacto_vertical == null:
		_cambiar_estado(Estado.CAIDA)
		return
	_normal_pared_actual = contacto_vertical.get_normal()

	_orientar_hacia_pared(_normal_pared_actual)
	velocity.x = -_normal_pared_actual.x * fuerza_agarre_pared
	velocity.y = minf(velocity.y + gravedad * delta, velocidad_deslizar_pared)


## Comprueba suelo, pared y cornisa después del movimiento de los estados de pared.
func _resolver_pared_especial() -> void:
	# Actualiza el contacto después de mover el cuerpo en agarre o deslizamiento.
	if is_on_floor():
		var contacto_vertical_suelo := _colision_lateral_en_grupo(GRUPO_PAREDES_VERTICALES)
		if contacto_vertical_suelo != null:
			_normal_pared_actual = contacto_vertical_suelo.get_normal()
			if _buscar_cornisa(_normal_pared_actual, contacto_vertical_suelo):
				_iniciar_subida_cornisa(_normal_pared_actual)
				return
		_esquiva_disponible = true
		_estaba_en_suelo = true
		_cambiar_estado(Estado.ATERRIZAJE)
		return
	_estaba_en_suelo = false
	if _estado not in [Estado.AGARRADO_PARED, Estado.DESLIZANDO_PARED]:
		return

	# Un contacto con una plataforma horizontal permite subir al llegar a su borde.
	var contacto_horizontal := _colision_lateral_en_grupo(GRUPO_PLATAFORMAS_HORIZONTALES)
	if contacto_horizontal != null:
		_normal_pared_actual = contacto_horizontal.get_normal()
		if _buscar_cornisa(_normal_pared_actual, contacto_horizontal):
			_iniciar_subida_cornisa(_normal_pared_actual)
		else:
			_cambiar_estado(Estado.CAIDA)
		return

	# Las paredes verticales mantienen el agarre y el salto repetido para ganar altura.
	var contacto_vertical := _colision_lateral_en_grupo(GRUPO_PAREDES_VERTICALES)
	if contacto_vertical == null:
		_cambiar_estado(Estado.CAIDA)
		return

	_normal_pared_actual = contacto_vertical.get_normal()
	if absf(_normal_pared_actual.x) < 0.7:
		_cambiar_estado(Estado.CAIDA)
		return
	if _buscar_cornisa(_normal_pared_actual, contacto_vertical):
		_iniciar_subida_cornisa(_normal_pared_actual)
		return
	_orientar_hacia_pared(_normal_pared_actual)


## Invierte las animaciones de pared según el lado en que está el muro.
func _orientar_hacia_pared(normal_pared: Vector2) -> void:
	# Si la pared está a la derecha, su normal apunta a la izquierda y reflejamos el sprite.
	# Esta regla sigue la orientación propia de las animaciones de pared.
	sprite.flip_h = normal_pared.x < 0.0
	if is_instance_valid(_vfx_pared):
		_vfx_pared.flip_h = sprite.flip_h


## Devuelve el primer choque lateral que pertenezca al grupo pedido.
func _colision_lateral_en_grupo(grupo: StringName) -> KinematicCollision2D:
	for indice in range(get_slide_collision_count()):
		var contacto := get_slide_collision(indice)
		if absf(contacto.get_normal().x) < 0.7:
			continue
		var nodo := contacto.get_collider() as Node
		if nodo != null and nodo.is_in_group(grupo):
			return contacto
	return null


##################################################
#### ESQUIVA Y ESCALERAS                      ####
##################################################
## Rueda hacia la entrada o retrocede si no hay dirección pulsada.
func _iniciar_esquiva(direccion: float) -> void:
	var hay_direccion := absf(direccion) > 0.05
	var mirando_a_derecha := sprite.flip_h != mirando_derecha
	_direccion_esquiva = signf(direccion) if hay_direccion else (-1.0 if mirando_a_derecha else 1.0)
	_esquiva_disponible = false
	_buffer_salto = 0.0
	velocity.x = _direccion_esquiva * velocidad_correr * 1.7
	_reproducir_sonido(SONIDO_ESQUIVA, _audio_movimiento, -7.0, randf_range(0.95, 1.05))
	_cambiar_estado(Estado.ESQUIVA)
	_reproducir("frontroll" if hay_direccion else "backdash", 1.35)


## Conserva el impulso y permite dirigir al personaje mientras termina la animación.
func _procesar_esquiva(delta: float, direccion: float) -> void:
	if absf(direccion) > 0.05:
		velocity.x = move_toward(velocity.x, _velocidad_horizontal_objetivo(direccion), aceleracion * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, frenado * 0.5 * delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)


## Devuelve true cuando arriba/abajo ha activado un Area2D del grupo "escaleras".
func _intentar_entrar_escalera(vertical: float) -> bool:
	if absf(vertical) < 0.05 or _estado in [Estado.TREPANDO_CORNISA, Estado.DESLIZAR_INICIO, Estado.DESLIZAR, Estado.DESLIZAR_FIN]:
		return false
	var escalera := _escalera_cercana()
	if escalera == null:
		return false
	global_position.x = escalera.global_position.x
	velocity = Vector2.ZERO
	_cambiar_estado(Estado.ESCALANDO_ESCALERA)
	return true


## Mueve al personaje por la zona de escalera y selecciona la animación de subida/bajada.
func _procesar_escalera(vertical: float) -> void:
	if _buffer_salto > 0.0:
		_buffer_salto = 0.0
		_cambiar_estado(Estado.CAIDA)
		velocity.y = fuerza_salto
		_reproducir_vfx("salto")
		return
	if not _en_escalera():
		_cambiar_estado(Estado.CAIDA if not is_on_floor() else Estado.QUIETO)
		return
	var horizontal := _eje("mover_izquierda", "mover_derecha")
	velocity.x = horizontal * velocidad_andar * 0.65
	if absf(horizontal) > 0.05:
		_mirar(horizontal)
	velocity.y = vertical * velocidad_escalera
	if absf(vertical) < 0.05:
		velocity.y = 0.0
		_reproducir("sideclimb_staticstand")
	elif vertical < 0.0:
		_reproducir("ladderclimb_upwardclimb")
	else:
		_reproducir("ladderclimb_downslide")


## Sale de la escalera al llegar al suelo, al extremo o a una plataforma superior.
func _revisar_salida_escalera(vertical: float) -> void:
	if not _en_escalera() or (is_on_floor() and vertical > 0.05):
		velocity.y = 0.0 if is_on_floor() else velocity.y
		_cambiar_estado(Estado.QUIETO if is_on_floor() else Estado.CAIDA)
	elif is_on_floor() and vertical < -0.05:
		velocity.y = 0.0
		_cambiar_estado(Estado.SALIR_ESCALERA)


## Busca la primera zona de escalera que esté tocando el detector del personaje.
func _escalera_cercana() -> Area2D:
	for area in detector_escalera.get_overlapping_areas():
		if area.is_in_group("escaleras"):
			return area
	return null


## Atajo para consultar si el detector sigue dentro de una zona de escalera.
func _en_escalera() -> bool:
	return _escalera_cercana() != null


##################################################
#### CONTACTOS Y DETECCIÓN DE CORNISAS        ####
##################################################
## Resuelve aterrizajes y activa la mecánica adecuada según el tipo de superficie.
func _resolver_contactos() -> void:
	if is_on_floor():
		var contacto_vertical_suelo := _colision_lateral_en_grupo(GRUPO_PAREDES_VERTICALES)
		if contacto_vertical_suelo != null and _estado != Estado.ATACANDO:
			_normal_pared_actual = contacto_vertical_suelo.get_normal()
			if _buscar_cornisa(_normal_pared_actual, contacto_vertical_suelo):
				_iniciar_subida_cornisa(_normal_pared_actual)
				return
		_esquiva_disponible = true
		if not _estaba_en_suelo and _estado not in [Estado.DESLIZAR_INICIO, Estado.DESLIZAR, Estado.DESLIZAR_FIN, Estado.TREPANDO_CORNISA, Estado.ATACANDO]:
			_cambiar_estado(Estado.ATERRIZAJE)
		elif _estado in [Estado.CAIDA, Estado.SALTO, Estado.TRANSICION, Estado.DESLIZANDO_PARED, Estado.AGARRADO_PARED]:
			_cambiar_estado(Estado.ATERRIZAJE)
		_estaba_en_suelo = true
	else:
		_estaba_en_suelo = false

	# Tras un salto de pared se ignora el contacto unos instantes para poder despegar.
	if not is_on_wall() or _tiempo_bloqueo_pared > 0.0:
		return
	if _estado in [Estado.ESQUIVA, Estado.TREPANDO_CORNISA, Estado.ESCALANDO_ESCALERA, Estado.SALIR_ESCALERA, Estado.ATACANDO]:
		return

	# Las plataformas horizontales suben al personaje automáticamente al alcanzar el borde.
	var contacto_horizontal := _colision_lateral_en_grupo(GRUPO_PLATAFORMAS_HORIZONTALES)
	if contacto_horizontal != null:
		_normal_pared_actual = contacto_horizontal.get_normal()
		if _buscar_cornisa(_normal_pared_actual, contacto_horizontal):
			_iniciar_subida_cornisa(_normal_pared_actual)
		return

	# Solo una pared marcada como vertical activa el agarre y los saltos para escalar.
	var contacto_vertical := _colision_lateral_en_grupo(GRUPO_PAREDES_VERTICALES)
	if contacto_vertical == null or is_on_floor():
		return
	var normal := contacto_vertical.get_normal()
	_normal_pared_actual = normal
	if _buscar_cornisa(normal, contacto_vertical):
		_iniciar_subida_cornisa(normal)
		return

	# El primer contacto inicia la breve ventana en la que se puede saltar de la pared.
	_tiempo_agarre_pared = tiempo_agarre_pared
	_orientar_hacia_pared(normal)
	velocity = Vector2(-normal.x * fuerza_agarre_pared, 0.0)
	_cambiar_estado(Estado.AGARRADO_PARED)


## Usa rayos de física para encontrar el borde superior de la pared y comprobar su espacio.
func _buscar_cornisa(normal_pared: Vector2, contacto: KinematicCollision2D) -> bool:
	if absf(normal_pared.x) < 0.7:
		return false
	# Usa el punto de contacto de la pared o plataforma para buscar su borde superior.
	var pared_x := contacto.get_position().x
	var dentro_x := pared_x - normal_pared.x * 3.0
	var inicio := Vector2(dentro_x, global_position.y - 105.0)
	var fin := Vector2(dentro_x, global_position.y + 60.0)
	var impacto := _rayo_mundo(inicio, fin)
	if impacto.is_empty() or impacto.normal.y > -0.7:
		return false
	var altura_objetivo: float = impacto.position.y - 34.0
	if absf(global_position.y - altura_objetivo) > margen_vertical_cornisa:
		return false
	if not _hay_espacio_para_subir(pared_x, impacto.position.y, normal_pared):
		return false
	_objetivo_cornisa = Vector2(pared_x - normal_pared.x * (RADIO_COLISION + 7.0), altura_objetivo)
	return true


## Comprueba con un rayo vertical que no haya techo bloqueando la subida a la cornisa.
func _hay_espacio_para_subir(pared_x: float, altura: float, normal_pared: Vector2) -> bool:
	var origen := Vector2(pared_x - normal_pared.x * (RADIO_COLISION + 1.0), altura - 54.0)
	var destino := Vector2(pared_x - normal_pared.x * (RADIO_COLISION + 1.0), altura + 4.0)
	var impacto := _rayo_mundo(origen, destino)
	return impacto.is_empty() or impacto.normal.y < -0.7

##################################################
#### COMBATE                                  ####
##################################################
func recibir_golpe_ligero(atacante: CharacterBody2D) -> void:
	if _estado == Estado.MUERTO:
		return
	match _defensa_activa():
		EstadoDefensa.PARRY:
			_resolver_parry(atacante, postura_por_parry_ligero)

		EstadoDefensa.BLOQUEO:
			_reproducir_sonido_aleatorio(SONIDOS_BLOQUEO_LIGERO, _audio_impacto, -5.0)
			_reproducir_vfx_golpe()
			if estadisticas.recibir_dano_postura(postura_por_bloqueo_ligero):
				print(get_parent().name, " ha roto su postura")

		EstadoDefensa.SIN_DEFENSA:
			_reproducir_sonido_aleatorio(SONIDOS_GOLPE_CORPORAL, _audio_impacto, -7.0)
			_reproducir_vfx_golpe()
			if not estadisticas.recibir_dano(dano_ligero):
				_entrar_golpeado(atacante)

func recibir_golpe_pesado(atacante: CharacterBody2D, nivel_carga: float) -> void:
	if _estado == Estado.MUERTO:
		return
	# El daño y la postura escalan con la carga (0.0 = base, 1.0 = máximo).
	var daño := dano_pesado * lerpf(1.0, multiplicador_carga_maxima, nivel_carga)
	var daño_postura := postura_por_bloqueo_pesado * lerpf(1.0, multiplicador_carga_maxima, nivel_carga)
	match _defensa_activa():
		EstadoDefensa.PARRY:
			_resolver_parry(atacante, postura_por_parry_pesado)

		EstadoDefensa.BLOQUEO:
			_reproducir_sonido(SONIDO_BLOQUEO_PESADO, _audio_impacto, -3.0, randf_range(0.95, 1.05))
			_reproducir_vfx_golpe()   # ← VFX al bloquear
			if estadisticas.recibir_dano_postura(daño_postura):
				print(get_parent().name, " ha roto su postura")

		EstadoDefensa.SIN_DEFENSA:
			_reproducir_sonido_aleatorio(SONIDOS_GOLPE_CORPORAL, _audio_impacto, -3.0, 0.92)
			_reproducir_vfx_golpe()   # ← VFX al recibir el golpe
			if not estadisticas.recibir_dano(daño):
				_entrar_golpeado(atacante, empuje_golpe_pesado)

func _resolver_parry(atacante: CharacterBody2D, dano_postura: float) -> void:
	estado_defensa = EstadoDefensa.BLOQUEO
	_reproducir_sonido_aleatorio(SONIDOS_PARRY, _audio_impacto, -1.0)
	sprite.play("block_block", velocidad_destello_parry)
	_reproducir_vfx("estocada")
	atacante.recibir_parry(self, dano_postura)

func recibir_parry(defensor: CharacterBody2D, dano_postura: float) -> void:
	if _estado == Estado.MUERTO:
		return
	if estadisticas.recibir_dano_postura(dano_postura):
		print(get_parent().name, " ha roto su postura")
		
## Empieza la transicion de defensa
func _iniciar_defensa() -> void:
	_cambiar_estado(Estado.DEFENDIENDO)
	estado_defensa = EstadoDefensa.PARRY
	sprite.play("block_start", velocidad_transicion_defensa)

## true solo cuando la animacion de parry esta dentro de la configuracion de la ventana de parry
## True only while block_start is inside the configured parry frame window.
func _parry_activo() -> bool:
	return estado_defensa == EstadoDefensa.PARRY \
		and String(sprite.animation) == "block_start" \
		and sprite.frame >= frame_inicio_parry \
		and sprite.frame <= frame_fin_parry


## Effective defense this frame.
func _defensa_activa() -> EstadoDefensa:
	if estado_defensa == EstadoDefensa.PARRY and not _parry_activo():
		return EstadoDefensa.BLOQUEO   # guard partially raised
	return estado_defensa

## Returns true only when the character can raise its guard right now.
func _puede_defenderse() -> bool:
	if not is_on_floor():
		return false
	return _estado not in [
		Estado.MUERTO, Estado.GOLPEADO, Estado.ATACANDO,
		Estado.CARGANDO_PESADO, Estado.ATACANDO_PESADO,
		Estado.ESQUIVA,
		Estado.TREPANDO_CORNISA, Estado.ESCALANDO_ESCALERA,
		Estado.SALIR_ESCALERA, Estado.AGARRADO_PARED, Estado.DESLIZANDO_PARED
	]


## Starts the guard-down transition. The state exits when block_end finishes.
func _terminar_defensa() -> void:
	if estado_defensa == EstadoDefensa.SIN_DEFENSA:
		return
	estado_defensa = EstadoDefensa.SIN_DEFENSA
	_reproducir("block_end", velocidad_transicion_defensa)

## Returns control to the normal state machine after block_end.
func _salir_defensa() -> void:
	if _estado != Estado.DEFENDIENDO:
		return
	if is_on_floor():
		_estado_en_suelo()
	else:
		_cambiar_estado(Estado.CAIDA)
## Inicia el combo o guarda la pulsación si ya se está atacando.
func _iniciar_o_encadenar_ataque() -> void:
	# Si ya estamos atacando, guardamos la pulsación para el siguiente golpe.
	if _estado == Estado.ATACANDO:
		if not en_recuperacion:
			ataque_buffereado = true
		return

	if not is_on_floor():
		return

	combo_paso = 1
	_cambiar_estado(Estado.ATACANDO)
	_reproducir_paso_combo()


## Reinicia los tiempos y la hitbox del golpe actual y reproduce su animación.
func _reproducir_paso_combo() -> void:
	en_recuperacion = false
	ataque_buffereado = false
	hitbox_ataque.monitoring = false
	objetivos_golpeados.clear()
	sprite.play("attack%d" % combo_paso)
	print(get_parent().name, " ataque ligero ", combo_paso)

## Empieza a cargar el ataque pesado. Reproduce la animación de carga y un VFX.
## Empieza la carga. Fase 1: la animación de carga se reproduce completa.
func _iniciar_carga_pesado() -> void:
	cargando_pesado = true
	carga_completa = false
	tiempo_carga_extra = 0.0
	nivel_carga = 0.0
	ataque_actual_pesado = true
	_reproducir_sonido(SONIDO_CARGA, _audio_ataque, -7.0)
	_cambiar_estado(Estado.CARGANDO_PESADO)
	_vfx_carga = _reproducir_vfx("carga", true)

## Mantiene al personaje quieto y, solo en la fase 2, acumula el daño extra.
func _procesar_carga_pesado(delta: float) -> void:
	# Siempre frenamos el movimiento mientras cargamos.
	velocity.x = move_toward(velocity.x, 0.0, frenado * delta)
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravedad * delta, velocidad_max_caida)

	# Fase 1: no acumulamos nada, la animación sigue su curso.
	if not carga_completa:
		return

	# Fase 2: el tiempo extra sube el daño hasta el máximo.
	tiempo_carga_extra = minf(tiempo_carga_extra + delta, tiempo_carga_extra_maximo)
	var duracion := maxf(tiempo_carga_extra_maximo, 0.001)
	nivel_carga = clampf(tiempo_carga_extra / duracion, 0.0, 1.0)

## Cancela la carga si se suelta antes de que termine la animación (fase 1).
func _cancelar_carga_pesado() -> void:
	cargando_pesado = false
	carga_completa = false
	tiempo_carga_extra = 0.0
	nivel_carga = 0.0
	ataque_actual_pesado = false
	if is_instance_valid(_audio_ataque):
		_audio_ataque.stop()
	_detener_vfx_carga()
	hitbox_ataque.monitoring = false
	if is_on_floor():
		_estado_en_suelo()
	else:
		_cambiar_estado(Estado.CAIDA)

### Lanza el golpe pesado con el daño acumulado. Solo se permite en la fase 2.
func _soltar_carga_pesado() -> void:
	if not cargando_pesado or not carga_completa:
		return
	cargando_pesado = false
	_detener_vfx_carga()
	_cambiar_estado(Estado.ATACANDO_PESADO)
	# El daño se calcula en recibir_golpe_pesado usando nivel_carga.

## Detiene el VFX de carga.
func _detener_vfx_carga() -> void:
	if is_instance_valid(_vfx_carga):
		_vfx_carga.queue_free()
	_vfx_carga = null
	
##################################################
#### RECIBIR GOLPES                           ####
##################################################
## Interrumpe lo que esté haciendo, lo empuja lejos del atacante y reproduce la animación de golpe.
func _entrar_golpeado(atacante: CharacterBody2D, empuje: float = empuje_golpe) -> void:
	# Si estaba trepando, la subida se cancela: cuenta como golpe en el aire y acaba en caída.
	var trepando := _estado == Estado.TREPANDO_CORNISA

	hitbox_ataque.monitoring = false
	combo_paso = 0
	ataque_buffereado = false
	en_recuperacion = false
	cargando_pesado = false
	carga_completa = false
	tiempo_carga_extra = 0.0
	nivel_carga = 0.0
	ataque_actual_pesado = false
	_detener_vfx_carga()
	_buffer_salto = 0.0

	var direccion_empuje := signf(global_position.x - atacante.global_position.x)
	if direccion_empuje == 0.0:
		direccion_empuje = -1.0 if mirando_derecha else 1.0
	velocity = Vector2(direccion_empuje * empuje, 0.0)

	_cambiar_estado(Estado.GOLPEADO)
	var en_suelo := is_on_floor() and not trepando
	# play() does not rewind an animation that is already playing: stop it first.
	sprite.stop()
	sprite.play("hit" if en_suelo else "air_hit")

##################################################
#### MUERTE Y REAPARICIÓN                     ####
##################################################
## Vuelve al punto inicial. Si viene de morir, también restaura vida y postura.
func reaparecer(posicion: Vector2) -> void:
	global_position = posicion
	velocity = Vector2.ZERO

	# Reactivar colisión física con otros jugadores
	collision_layer = 2
	collision_mask = 3  # environment + player_body

	# Reactivar daño
	$Hurtbox.monitoring = true
	$Hurtbox.monitorable = true
	$HitboxAtaque.monitoring = false
	
	#Restablezco estadisticas
	estadisticas.restaurar()

	_cambiar_estado(Estado.QUIETO)

##################################################
#### SUBIDA DE CORNISAS                       ####
##################################################
## Guarda el punto inicial y reproduce climb mientras el cuerpo sube progresivamente.
func _iniciar_subida_cornisa(normal_pared: Vector2) -> void:
	_inicio_subida_cornisa = global_position
	_progreso_subida_cornisa = 0.0
	_duracion_subida_cornisa = _duracion_animacion("ledgegrab_climb") / velocidad_trepada_cornisa
	# Al trepar una plataforma, mira hacia dentro de ella; la pared usa otra orientación de sprite.
	_mirar(-normal_pared.x)
	velocity = Vector2.ZERO
	_buffer_salto = 0.0
	_cambiar_estado(Estado.TREPANDO_CORNISA)


## Eleva primero al personaje y después lo desplaza sobre la plataforma.
func _procesar_subida_cornisa(delta: float) -> void:
	velocity = Vector2.ZERO
	_progreso_subida_cornisa = minf(_progreso_subida_cornisa + delta / _duracion_subida_cornisa, 1.0)
	var fase_vertical := 0.62
	if _progreso_subida_cornisa < fase_vertical:
		var progreso_vertical := _suavizar(_progreso_subida_cornisa / fase_vertical)
		global_position = Vector2(
			_inicio_subida_cornisa.x,
			lerpf(_inicio_subida_cornisa.y, _objetivo_cornisa.y, progreso_vertical)
		)
	else:
		var progreso_horizontal := _suavizar((_progreso_subida_cornisa - fase_vertical) / (1.0 - fase_vertical))
		global_position = Vector2(
			lerpf(_inicio_subida_cornisa.x, _objetivo_cornisa.x, progreso_horizontal),
			_objetivo_cornisa.y
		)


## Suaviza el inicio y el final de cada tramo del movimiento.
func _suavizar(progreso: float) -> float:
	return progreso * progreso * (3.0 - 2.0 * progreso)


## Obtiene la duración de ledgegrab_climb para sincronizarla con el movimiento del cuerpo.
func _duracion_animacion(nombre: String) -> float:
	var velocidad_animacion: float = sprite.sprite_frames.get_animation_speed(nombre) * absf(sprite.speed_scale)
	if velocidad_animacion <= 0.0:
		return 0.5
	var duracion_en_fotogramas := 0.0
	for indice in range(sprite.sprite_frames.get_frame_count(nombre)):
		duracion_en_fotogramas += sprite.sprite_frames.get_frame_duration(nombre, indice)
	return maxf(duracion_en_fotogramas / velocidad_animacion, 0.1)


## Termina la reincorporación y devuelve el control normal al personaje.
func _finalizar_subida_cornisa() -> void:
	global_position = _objetivo_cornisa
	velocity = Vector2.ZERO
	_esquiva_disponible = true
	_estaba_en_suelo = true
	_cambiar_estado(Estado.QUIETO)


## Lanza un rayo que ignora al propio personaje y solo consulta colisiones físicas.
func _rayo_mundo(origen: Vector2, destino: Vector2) -> Dictionary:
	var parametros := PhysicsRayQueryParameters2D.create(origen, destino, collision_mask, [get_rid()])
	parametros.collide_with_areas = false
	return get_world_2d().direct_space_state.intersect_ray(parametros)


##################################################
#### COLISIONES Y POSTURA                     ####
##################################################
## Reduce la cápsula y la baja para mantener los pies en el mismo sitio.
func _poner_colision_agachada() -> void:
	if forma_capsula == null:
		return
	var diferencia := ALTURA_COLISION_NORMAL - ALTURA_COLISION_AGACHADO
	forma_capsula.height = ALTURA_COLISION_AGACHADO
	colision.position.y = 3.0 + diferencia * 0.5


## Restaura la altura y posición normal de la cápsula.
func _poner_colision_normal() -> void:
	if forma_capsula == null:
		return
	forma_capsula.height = ALTURA_COLISION_NORMAL
	colision.position.y = 3.0


## Comprueba con test_move si hay espacio para crecer sin atravesar un techo.
func _puede_ponerse_de_pie() -> bool:
	if forma_capsula == null or forma_capsula.height >= ALTURA_COLISION_NORMAL:
		return true
	var subida := ALTURA_COLISION_NORMAL - forma_capsula.height
	return not test_move(global_transform, Vector2.UP * subida)


##################################################
#### ANIMACIÓN Y MÁQUINA DE ESTADOS            ####
##################################################
## Escoge animaciones de suelo, salto, caída y carrera sin interrumpir estados especiales.
func _actualizar_animacion(direccion: float) -> void:
	
	if _estado == Estado.ATACANDO or _estado == Estado.CARGANDO_PESADO or _estado == Estado.ATACANDO_PESADO:
		return

	if _estado == Estado.AGACHADO:
		if not is_on_floor():
			_cambiar_estado(Estado.CAIDA)
		else:
			_reproducir("crouch_walk" if absf(velocity.x) > 15.0 else "crouch_idle")
		return
	if not is_on_floor():
		if _estado in [Estado.TREPANDO_CORNISA, Estado.ESCALANDO_ESCALERA, Estado.SALIR_ESCALERA, Estado.AGARRADO_PARED, Estado.DESLIZANDO_PARED, Estado.AGACHAR, Estado.LEVANTAR, Estado.DESLIZAR_INICIO, Estado.DESLIZAR, Estado.DESLIZAR_FIN, Estado.ESQUIVA, Estado.TRANSICION]:
			return
		if velocity.y < 0.0:
			if _estado != Estado.SALTO:
				_cambiar_estado(Estado.SALTO)
		else:
			if _estado != Estado.CAIDA:
				_cambiar_estado(Estado.CAIDA)
		return
	if _estado in [Estado.TREPANDO_CORNISA, Estado.ESCALANDO_ESCALERA, Estado.SALIR_ESCALERA, Estado.AGARRADO_PARED, Estado.DESLIZANDO_PARED, Estado.AGACHAR, Estado.LEVANTAR, Estado.DESLIZAR_INICIO, Estado.DESLIZAR, Estado.DESLIZAR_FIN, Estado.ESQUIVA, Estado.CORRIDA_INICIO, Estado.CORRIDA_FIN, Estado.TRANSICION, Estado.ATERRIZAJE]:
		return

	var moviendo := absf(velocity.x) > 10.0 or absf(direccion) > 0.05
	var quiere_correr := moviendo and _quiere_correr(direccion)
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
		Estado.SALTO, Estado.CAIDA:
			_estado_en_suelo()
		_:
			pass


## Decide la animación de reposo, caminar, correr o levantarse tras una transición.
func _estado_en_suelo() -> void:
	if forma_capsula.height < ALTURA_COLISION_NORMAL:
		if _accion_pulsada("mover_abajo") or not _puede_ponerse_de_pie():
			_cambiar_estado(Estado.AGACHADO)
		else:
			_cambiar_estado(Estado.LEVANTAR)
	elif _accion_pulsada("mover_abajo") and not _puede_ponerse_de_pie():
		_cambiar_estado(Estado.AGACHADO)
	elif absf(velocity.x) > 10.0:
		if _quiere_correr(_eje("mover_izquierda", "mover_derecha")):
			_cambiar_estado(Estado.CORRIDA_INICIO)
		else:
			_cambiar_estado(Estado.ANDANDO)
	else:
		_cambiar_estado(Estado.QUIETO)


## Continúa las secuencias que usan animaciones one-shot cuando llegan al último frame.
func _al_terminar_animacion() -> void:
	match _estado:
		Estado.CORRIDA_INICIO:
			_cambiar_estado(Estado.CORRIDA if _quiere_correr(_eje("mover_izquierda", "mover_derecha")) else Estado.CORRIDA_FIN)
		Estado.CORRIDA_FIN:
			_estado_en_suelo()
		Estado.TRANSICION:
			_cambiar_estado(Estado.SALTO)
		Estado.ATERRIZAJE:
			_estado_en_suelo()
		Estado.AGACHAR:
			_cambiar_estado(Estado.AGACHADO)
		Estado.LEVANTAR:
			_poner_colision_normal()
			_estado_en_suelo()
		Estado.DESLIZAR_INICIO:
			_cambiar_estado(Estado.DESLIZAR)
		Estado.DESLIZAR_FIN:
			if _puede_ponerse_de_pie() and not _accion_pulsada("mover_abajo"):
				_poner_colision_normal()
				_estado_en_suelo()
			else:
				_cambiar_estado(Estado.AGACHADO)
		Estado.ESQUIVA:
			if is_on_floor():
				_estado_en_suelo()
			else:
				_cambiar_estado(Estado.CAIDA)
		Estado.SALIR_ESCALERA:
			_estado_en_suelo()
		Estado.AGARRADO_PARED:
			_reproducir("wallslide_loop")
		Estado.DESLIZANDO_PARED:
			_reproducir("wallslide_loop")
		Estado.TREPANDO_CORNISA:
			_finalizar_subida_cornisa()
		Estado.ATACANDO:
			if not en_recuperacion:
				if ataque_buffereado and combo_paso < pasos_combo_ligero:
					combo_paso += 1
					_reproducir_paso_combo()
				else:
					en_recuperacion = true
					ataque_buffereado = false
					hitbox_ataque.monitoring = false
					sprite.play("attack%d_recover" % combo_paso)
			else:
				combo_paso = 0
				en_recuperacion = false
				hitbox_ataque.monitoring = false
				if is_on_floor():
					_estado_en_suelo()
				else:
					_cambiar_estado(Estado.CAIDA)
		Estado.CARGANDO_PESADO:
			# Solo nos interesa cuando termina la animación de carga.
			if String(sprite.animation) != "chargeattack_charge":
				return
			# Fase 1 completada: ahora se permite atacar.
			carga_completa = true
			tiempo_carga_extra = 0.0
			nivel_carga = 0.0
			# Si el jugador soltó justo en el último frame, atacamos con daño base.
			if not _accion_pulsada("ataque_pesado"):
				_soltar_carga_pesado()
		Estado.ATACANDO_PESADO:
			ataque_actual_pesado = false
			en_recuperacion = false
			hitbox_ataque.monitoring = false
			if is_on_floor():
				_estado_en_suelo()
			else:
				_cambiar_estado(Estado.CAIDA)
		Estado.GOLPEADO:
			# Only a hit reaction ending should release the stun state.
			var animacion_golpe := String(sprite.animation)
			if animacion_golpe != "hit" and animacion_golpe != "air_hit":
				return
			if is_on_floor():
				_estado_en_suelo()
			else:
				_cambiar_estado(Estado.CAIDA)
		Estado.DEFENDIENDO:
			# Guard transitions: start -> held pose, or parry reaction -> held pose.
			var animacion_defensa := String(sprite.animation)
			if animacion_defensa == "block_start":
				# No attack arrived during the window: settle into the block.
				if _accion_pulsada("defensa"):
					estado_defensa = EstadoDefensa.BLOQUEO
					_reproducir("block_staticpose")
				else:
					_terminar_defensa()
			elif animacion_defensa == "block_block":
				# Parry reaction finished: keep the guard if still held.
				if _accion_pulsada("defensa"):
					_reproducir("block_staticpose")
				else:
					_terminar_defensa()
			elif animacion_defensa == "block_end":
				_salir_defensa()
		Estado.MUERTO:
			await get_tree().create_timer(tiempo_reaparicion).timeout
			reaparecer(_posicion_inicial)


## Cambia el estado una sola vez y asocia ese estado con su animación.
func _cambiar_estado(nuevo: Estado) -> void:
	if _estado == nuevo:
		return
	# El VFX de pared solo vive mientras el estado siga siendo el deslizamiento.
	if _estado in [Estado.AGARRADO_PARED, Estado.DESLIZANDO_PARED] and nuevo not in [Estado.AGARRADO_PARED, Estado.DESLIZANDO_PARED]:
		_detener_vfx_pared()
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
			_reproducir_sonido(SONIDO_ATERRIZAJE, _audio_movimiento, -6.0, randf_range(0.95, 1.05))
			_reproducir("air_landing")
			_reproducir_vfx("aterrizaje")
		Estado.AGACHAR:
			_reproducir("crouch_getdown")
		Estado.AGACHADO:
			_reproducir("crouch_idle")
		Estado.LEVANTAR:
			_reproducir("crouch_getup")
		Estado.DESLIZAR_INICIO:
			_reproducir("slide_start")
		Estado.DESLIZAR:
			_reproducir("slide_loop")
		Estado.DESLIZAR_FIN:
			_reproducir("slide_end")
		Estado.ESQUIVA:
			pass
		Estado.ESCALANDO_ESCALERA:
			_reproducir("sideclimb_staticstand")
		Estado.SALIR_ESCALERA:
			_reproducir("ladderclimb_edgeclimb")
		Estado.AGARRADO_PARED:
			_reproducir("wallslide_contact")
			_iniciar_vfx_pared()
		Estado.DESLIZANDO_PARED:
			# Si contact sigue en curso, se conserva hasta que termine.
			if sprite.animation != "wallslide_contact":
				_reproducir("wallslide_loop")
			_iniciar_vfx_pared()
		Estado.TREPANDO_CORNISA:
			_reproducir("ledgegrab_climb", velocidad_trepada_cornisa)
		Estado.CARGANDO_PESADO:
			_reproducir("chargeattack_charge")
		Estado.ATACANDO_PESADO:
			_reproducir("chargeattack_attack")
		Estado.MUERTO:
			_reproducir("death")


##################################################
#### ORIENTACIÓN Y EFECTOS VISUALES            ####
##################################################
## Refleja horizontalmente el sprite según la dirección de movimiento deseada.
func _mirar(direccion: float) -> void:
	sprite.flip_h = (direccion > 0.0) != mirando_derecha
	_actualizar_lado_hitbox(direccion)


## Coloca la hitbox al lado al que mira el personaje, sin cambiar su distancia.
func _actualizar_lado_hitbox(direccion: float) -> void:
	if colision_hitbox_ataque == null or is_zero_approx(direccion):
		return
	var distancia := absf(colision_hitbox_ataque.position.x)
	colision_hitbox_ataque.position.x = distancia * signf(direccion)


## Evita reiniciar una animación si ya se está reproduciendo.
func _reproducir(nombre: String, multiplicador_velocidad: float = 1.0) -> void:
	if sprite.animation != nombre:
		sprite.play(nombre, multiplicador_velocidad)


## Crea un canal espacial independiente para no cortar pisadas, golpes y bloqueos entre sí.
func _crear_reproductor_audio(nombre: String) -> AudioStreamPlayer2D:
	var reproductor := AudioStreamPlayer2D.new()
	reproductor.name = nombre
	reproductor.max_distance = 1200.0
	add_child(reproductor)
	return reproductor


## Reproduce un efecto en el canal que corresponde a su tipo de acción.
func _reproducir_sonido(
	sonido: AudioStream,
	canal: AudioStreamPlayer2D,
	volumen_db: float = 0.0,
	tono: float = 1.0
) -> void:
	if sonido == null or not is_instance_valid(canal):
		return
	canal.stop()
	canal.stream = sonido
	canal.volume_db = volumen_db
	canal.pitch_scale = tono
	canal.play()


func _reproducir_sonido_aleatorio(
	sonidos: Array,
	canal: AudioStreamPlayer2D,
	volumen_db: float = 0.0,
	tono: float = 1.0
) -> void:
	if sonidos.is_empty():
		return
	var sonido: AudioStream = sonidos[randi_range(0, sonidos.size() - 1)]
	_reproducir_sonido(sonido, canal, volumen_db, tono * randf_range(0.96, 1.04))


func _reproducir_pisada(animacion: String) -> void:
	var volumen_db := -7.0
	var tono := 1.0
	if animacion == "run_loop":
		volumen_db = -5.0
		tono = 1.08
	elif animacion == "crouch_walk":
		volumen_db = -12.0
		tono = 0.84
	_reproducir_sonido_aleatorio(SONIDOS_PISADAS, _audio_movimiento, volumen_db, tono)


## Instancia un VFX en el punto actual; si sigue_al_personaje, se mueve con él.
func _reproducir_vfx(
	nombre: String,
	sigue_al_personaje: bool = false,
	desplazamiento: Vector2 = Vector2.ZERO
) -> Node:
	var efecto = ESCENA_VFX.instantiate()
	if sigue_al_personaje:
		add_child(efecto)
		efecto.position = desplazamiento
	else:
		# Los efectos de suelo se quedan en el mundo, no suben con el personaje.
		var contenedor := get_tree().current_scene
		if contenedor == null:
			contenedor = get_parent()
		contenedor.add_child(efecto)
		efecto.global_position = global_position + desplazamiento
	efecto.reproducir(nombre, sprite.flip_h)
	return efecto
	
	## Reproduce el efecto visual de impacto en la posición del personaje golpeado.
func _reproducir_vfx_golpe() -> void:
	_reproducir_vfx("golpe")


## Mantiene el efecto de la pared mientras el personaje resbala por ella.
func _iniciar_vfx_pared() -> void:
	if is_instance_valid(_vfx_pared):
		return
	var efecto = ESCENA_VFX.instantiate()
	add_child(efecto)
	efecto.reproducir("pared", sprite.flip_h)
	_vfx_pared = efecto


## Libera el efecto de pared al abandonar el deslizamiento.
func _detener_vfx_pared() -> void:
	if is_instance_valid(_vfx_pared):
		_vfx_pared.queue_free()
	_vfx_pared = null


##################################################
#### ENTRADAS DE TECLADO Y MANDO               ####
##################################################
## Lee una vez por tick las entradas del dispositivo asignado a esta instancia.
func _actualizar_entradas() -> void:
	_entrada_anterior = _entrada_actual.duplicate()
	_entrada_actual.clear()
	for accion in ["mover_izquierda", "mover_derecha", "mover_arriba", "mover_abajo", "saltar", "dash", "ataque_ligero", "ataque_pesado", "defensa"]:
		_entrada_actual[accion] = _leer_accion(accion)


func _accion_pulsada(accion: String) -> bool:
	return bool(_entrada_actual.get(accion, false))


func _accion_just_pulsada(accion: String) -> bool:
	return _accion_pulsada(accion) and not bool(_entrada_anterior.get(accion, false))


func _accion_just_soltada(accion: String) -> bool:
	return not _accion_pulsada(accion) and bool(_entrada_anterior.get(accion, false))


func _nombre_accion(accion: String) -> String:
	return "j" + str(numero_jugador) + "_" + accion


func _leer_accion(accion: String) -> bool:
	return Input.is_action_pressed(_nombre_accion(accion))


func _eje(accion_negativa: String, accion_positiva: String) -> float:
	return Input.get_axis(_nombre_accion(accion_negativa), _nombre_accion(accion_positiva))


##################################################
#### SEÑALES DE COMBATE                       ####
##################################################
func _on_hitbox_ataque_area_entered(area: Area2D) -> void:
	if _estado == Estado.MUERTO:
		return
	if area.get_parent() == self:
		return
		
	if objetivos_golpeados.has(area):
		return
		
	objetivos_golpeados.append(area)
	
	var rival := area.get_parent() as CharacterBody2D
	
	if rival != null:
		if ataque_actual_pesado and rival.has_method("recibir_golpe_pesado"):
			rival.recibir_golpe_pesado(self, nivel_carga)
		elif rival.has_method("recibir_golpe_ligero"):
			rival.recibir_golpe_ligero(self)

## Encadena el siguiente golpe cuando la animación actual llega a su frame de cancelación.

func _al_cambiar_frame() -> void:
	var animacion := String(sprite.animation)
	# Walk/run/crouch use the two visible footfalls in their ten-frame loop.
	if animacion in ["walk", "run_loop", "crouch_walk"] and sprite.frame in [1, 6]:
		_reproducir_pisada(animacion)

	if _estado != Estado.ATACANDO and _estado != Estado.ATACANDO_PESADO:
		return
	if en_recuperacion:
		return
	
	# Ataque pesado: ventana de impacto en sus propios frames.
	if _estado == Estado.ATACANDO_PESADO:
		if String(sprite.animation) == "chargeattack_attack":
			# chargeattack_attack tiene 9 frames; impacto en el frame 1 (0-indexado).
			if sprite.frame == 1:
				var volumen_ataque := lerpf(-3.0, 0.0, nivel_carga)
				var tono_ataque := lerpf(1.0, 0.86, nivel_carga)
				_reproducir_sonido(SONIDO_ATAQUE_PESADO, _audio_ataque, volumen_ataque, tono_ataque)
				hitbox_ataque.monitoring = true
				objetivos_golpeados.clear()
				print(get_parent().name, " golpe pesado en frame ", sprite.frame)
			if sprite.frame > 3:
				hitbox_ataque.monitoring = false
		return

	if String(sprite.animation) != "attack%d" % combo_paso:
		return

	var idx := combo_paso - 1

	# Activa la hitbox justo en el frame de impacto del golpe actual.
	if sprite.frame == frame_inicio_impacto[idx]:
		var sonido_ataque: AudioStream = SONIDOS_ATAQUE_LIGERO[(combo_paso - 1) % SONIDOS_ATAQUE_LIGERO.size()]
		_reproducir_sonido(sonido_ataque, _audio_ataque, -6.0, randf_range(0.96, 1.04))
		hitbox_ataque.monitoring = true
		objetivos_golpeados.clear()
		print(get_parent().name, " golpea en frame ", sprite.frame)

	# Desactiva la hitbox al salir de la ventana de impacto.
	if sprite.frame > frame_fin_impacto[idx]:
		hitbox_ataque.monitoring = false

	var total := sprite.sprite_frames.get_frame_count(sprite.animation)
	var frame_cancelacion := int(total * fraccion_cancelacion)

	# Solo encadena si el jugador volvió a pulsar durante el golpe.
	if ataque_buffereado and sprite.frame >= frame_cancelacion:
		_avanzar_combo()
## Avanza al siguiente paso del combo si aún quedan golpes disponibles.
func _avanzar_combo() -> void:
	if combo_paso >= pasos_combo_ligero:
		return
	combo_paso += 1
	_reproducir_paso_combo()


func _on_derrotado() -> void:
	hitbox_ataque.monitoring = false
	combo_paso = 0
	ataque_buffereado = false
	en_recuperacion = false
	cargando_pesado = false
	carga_completa = false
	tiempo_carga_extra = 0.0
	nivel_carga = 0.0
	ataque_actual_pesado = false
	_detener_vfx_carga()
	_buffer_salto = 0.0
	velocity = Vector2.ZERO

	# Desactivar daño
	$Hurtbox.monitoring = false
	$Hurtbox.monitorable = false
	$HitboxAtaque.monitoring = false

	# Desactivar colisión física con otros jugadores (se pueden atravesar)
	collision_layer = 0
	collision_mask = 1  # solo environment (suelo)

	_cambiar_estado(Estado.MUERTO)
