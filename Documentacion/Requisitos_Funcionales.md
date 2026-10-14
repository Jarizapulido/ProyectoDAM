# Documentación Party-Game (Nidhogg & Stick Fight Style)

## Requisitos funcionales

---

# **1. CONFIGURACIÓN Y MULTIJUGADOR**

### **1.1 Gestión de sesión y controles**

* **RF-001: Selección de dispositivo de entrada**
**Descripción:** El sistema debe permitir a cada participante configurar y asignar su dispositivo de entrada (teclado o mando) antes o al inicio de la partida.
**Actores:** Jugador
* **RF-002: Configuración de partida local**
**Descripción:** El sistema debe permitir iniciar y configurar una partida multijugador local admitiendo de 2 a 4 jugadores simultáneos.
**Actores:** Jugador

### **1.2 Conectividad y red**

* **RF-003: Conexión local multijugador**
**Descripción:** El sistema debe gestionar las entradas y el renderizado simultáneo de múltiples jugadores en una misma pantalla (local).
**Actores:** Jugador
* **RF-004: Conexión en línea mediante servidor**
**Descripción:** El sistema debe permitir la conexión de jugadores a través de un servidor externo para el modo multijugador online (fase avanzada).
**Actores:** Jugador, Sistema

---

# **2. MECÁNICAS DE JUEGO Y COMBATE**

### **2.1 Movimiento y plataformeo**

* **RF-005: Desplazamiento en entorno 2D**
**Descripción:** El sistema debe permitir el movimiento fluido del personaje (correr, saltar y escalar) a través de secciones de plataformeo en un entorno bidimensional.
**Actores:** Jugador
* **RF-006: Avance direccional por ejes**
**Descripción:** El sistema debe registrar y premiar el avance de los jugadores a lo largo de uno de los dos ejes (X o Y) para aproximarse hacia la meta.
**Actores:** Jugador

### **2.2 Sistema de combate**

* **RF-007: Ataque y eliminación de rivales**
**Descripción:** El sistema debe permitir a los jugadores atacar a sus contrincantes con el objetivo de eliminarlos del mapa temporalmente.
**Actores:** Jugador
* **RF-008: Sistema de esquiva y parry**
**Descripción:** El sistema debe incluir mecánicas defensivas que permitan esquivar ataques o ejecutar un *parry* en el momento preciso para contrarrestar al rival.
**Actores:** Jugador

### **2.3 Clases y objetos**

* **RF-009: Selección de clase**
**Descripción:** El sistema debe permitir a los jugadores elegir una clase de personaje al inicio de la partida para diferenciar habilidades y estilos de juego.
**Actores:** Jugador
* **RF-010: Uso de objetos dinámicos**
**Descripción:** El sistema debe permitir la aparición, recogida y utilización de objetos aleatorios durante la partida para dotar de mayor dinamismo a los enfrentamientos.
**Actores:** Jugador

---

# **3. GESTIÓN DE PARTIDA Y VICTORIA**

### **3.1 Estados de la partida**

* **RF-011: Reaparición (Respawn)**
**Descripción:** El sistema debe gestionar la reaparición de los jugadores eliminados tras un breve periodo de tiempo en puntos específicos del mapa.
**Actores:** Sistema, Jugador
* **RF-012: Detección de meta y condición de victoria**
**Descripción:** El sistema debe detectar automáticamente cuando un jugador alcanza la meta final del nivel para declarar la victoria de la partida.
**Actores:** Sistema

---

## Requisitos no funcionales

* **RNF-001: Rendimiento**
El sistema debe ejecutarse de manera fluida y estable, manteniendo un rendimiento óptimo (mínimo de 60 FPS) en el motor Godot.
* **RNF-002: Compatibilidad de perifericos**
El sistema debe soportar de forma nativa e integrada múltiples dispositivos de entrada (diferentes tipos de mandos y teclados) sin conflictos de mapeo.
* **RNF-003: Escalabilidad de red**
El sistema de arquitectura debe estar preparado mediante un servidor externo para soportar la futura implementación del modo online con baja latencia.
* **RNF-004: Control de versiones**
El desarrollo del código fuente y recursos debe administrarse y versionarse mediante Git para facilitar el trabajo colaborativo del equipo.
* **RNF-005: Modularidad**
El código en Godot debe estructurarse de forma modular para permitir la fácil adición de nuevas clases, objetos y mapas en futuras actualizaciones.

---

## Actores

* **Jugador:** Usuario local o en red que participa activamente en la partida controlando a un personaje, configurando sus controles y ejecutando las acciones de combate y plataformeo.
* **Sistema:** Motor del juego (Godot) y servidor backend que gestionan las físicas, reglas de la partida, control de colisiones, detección de victoria y la conectividad de red.

---

## Casos de Uso

| Nº | Actor | Nombre | Descripción | RF |
| --- | --- | --- | --- | --- |
| **CU1** | Jugador | Configuración de controles | Permite asignar y configurar periféricos (teclado o mando) para cada participante. | RF-001 |
| **CU2** | Jugador | Configuración de partida local | Permite iniciar y configurar una sesión de juego multijugador local de 2 a 4 jugadores. | RF-002 |
| **CU3** | Jugador, Sistema | Conexión multijugador online | Permite conectarse a través del servidor externo para partidas en red (fase avanzada). | RF-003, RF-004 |
| **CU4** | Jugador | Movimiento y plataformas | Permite al personaje desplazarse, saltar y superar obstáculos en el entorno 2D. | RF-005 |
| **CU5** | Jugador | Avance hacia la meta | Permite avanzar a lo largo de los ejes X e Y del escenario para alcanzar la meta. | RF-006 |
| **CU6** | Jugador | Combate y defensa | Permite atacar a los oponentes, así como ejecutar movimientos de esquiva y *parry*. | RF-007, RF-008 |
| **CU7** | Jugador | Selección de clase y objetos | Permite elegir clase al comenzar y recoger/utilizar objetos dinámicos durante el combate. | RF-009, RF-010 |
| **CU8** | Sistema, Jugador | Gestión de reaparición | Permite reincorporar a la partida a un jugador tras ser eliminado. | RF-011 |
| **CU9** | Sistema | Verificación de victoria | Detecta la llegada a la meta de un jugador para finalizar la partida y anunciar al ganador. | RF-012 |