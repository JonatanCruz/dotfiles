---
name: backlog
description: "Parte un objetivo en un mapa de historias: columna vertebral de punta a punta, cortes con su resultado (el esqueleto primero), 10-15 historias verticales de una línea y los spikes de lo desconocido. Sin criterios ni implementación."
---

# Backlog

Un objetivo (una funcionalidad, un frente, una migración) se mapea antes de construir nada.
El dueño trae el objetivo y decide; tú escuchas, mapeas y partes. Las reglas del flujo
están en el `CLAUDE.md` global §Git y flujo. Los lineamientos, en `~/.claude/PRINCIPLES.md`:
léelo antes de proponer el mapa.

## Pasos

1. **Escucha el objetivo.** Lo que falte se pregunta, no se rellena. Aquí no se discute
   arquitectura, stack, patrones ni implementación.
2. **Lee la memoria del proyecto** (Engram: `mem_search` del objetivo). Cada decisión o
   regla del dueño vigente que condiciona el mapa se cita con su número.
3. **Columna vertebral.** Las actividades que recorre quien recibe el valor, de punta a
   punta y en orden, una línea cada una, con su fuente (contrato, alcance, ADR o regla
   del dueño). Va a lo ancho y poco profundo: sin `archivo:línea`.
4. **Distancia a producción.** Qué versión sirve producción y qué la separa de la rama
   principal, medido. El esqueleto tiene que recorrerla.
5. **Lo desconocido.** Lo que impide ordenar, partir o escribir criterios es un spike: una
   pregunta con límite de medio día a dos días, que entrega respuestas; su código no pasa a
   producción. Es el último recurso, después de intentar partir. Va con su pregunta y la
   historia a la que precede.
6. **Decisiones caras de cambiar** (cómo se despliega a producción, un contrato público, un
   dato irreversible): sólo identifícalas; el dueño decide.
7. **Cortes.** El primero es el **esqueleto**: el caso más delgado que cruza toda la
   columna vertebral hasta producción, con la infraestructura que necesita. Los demás
   agregan profundidad. Cada corte nombra el resultado que entrega; el último es el cierre.
8. **¿Debe existir?** Toda tarjeta que renombra, mueve, migra o mejora algo que existe
   lleva el uso medido de ese algo (llamadas, ejecuciones, consumidores), con el comando
   que lo mide. No la juzgas tú: la juzga un detractor con un encargo nuevo, y le das el
   objeto (la ruta y el sha de ese algo y el uso medido con su comando), no la tarjeta
   ("renombrar X") ni tu resumen. Si dice borrar, la tarjeta no entra; entra, si el dueño
   la ordena, la de borrarlo.
9. **Propón el mapa.** El dueño lo ajusta y lo aprueba.

## Reglas

- **No inventes requisitos.** Sólo mapeas lo que el dueño pidió o lo que el objetivo exige
  según su fuente. Un hueco se pregunta.
- **Cada historia es vertical**: cambia un comportamiento que se observa, atraviesa todas
  las capas hasta producción y entrega valor sola. Nunca se parte por capa.
- **El actor nunca es el desarrollador ni el sistema.** Una tarjeta sin comportamiento
  observable ("prod declara X", "el deploy crea Y") es una tarea: se combina con la
  primera historia que la necesita.
- **Objetivo técnico** (migración, refactor de infraestructura): el objetivo dice su valor
  (riesgo o costo que baja), la columna vertebral son los flujos que el cambio toca, y cada
  historia se escribe como el comportamiento nuevo de un flujo, observable en producción,
  sin actor.
- **Pocas historias**: 10-15 como máximo, una línea cada una, sin criterios ni estimación.
- **Una tarjeta nunca tiene versiones.** Su título es `<prefijo> <N>: …`, con N el siguiente
  entero del mapa, sin letras. Si una historia se parte, la original se cierra con un enlace
  a las nuevas.
- **Condición de fin del objetivo**, en una línea y verificable.

## Revisión del proceso, cada 10 historias

Cada historia cerrada tiene en su issue el comentario de `/par` §4 con tres números. Cada
10 historias cerradas se juntan, se publica el resultado en el milestone y se decide:

- **Tokens por historia**, separados por carril. El corto cuesta menos que el promedio del
  largo; si no, el criterio de §Carril de `/historia` se corrige.
- **PR que deshacen trabajo previo**: los de las 10 historias, y si alguno deshace a una
  historia anterior, con `~/.claude/bin/metricas-historia deshacen --desde <sha donde
  empezó el objetivo> <sha de cada PR>`. Se busca cerca de 0; cada uno se explica en el
  milestone con su causa.
- **Objeciones del detractor**, aceptadas contra descartadas, de `## Contrapeso`. Un solo
  umbral, el de `PRINCIPLES.md` §10: si más del 10 % de las objeciones de un paso son
  descartadas (inútiles), ese paso se corrige (el encargo del detractor o su
  `agents/detractor.md`). No hay cuota de aceptadas: una meta de aceptación empuja a
  aceptar.

## Dónde vive

En el tracker (en GitHub: un milestone por objetivo, una issue por historia y por spike),
no en un archivo. El mapa va en la descripción del milestone. El avance se reporta desde
ahí, nunca de memoria.

## Formato (descripción del milestone)

```markdown
## Objetivo
<qué y para quién; en un objetivo técnico, el riesgo o costo que baja>
Termina cuando: <condición verificable>
Distancia a producción: <qué sirve prod y qué la separa de la rama principal, con fecha>
Decisiones caras: <las que apliquen, con la decisión del dueño, o "ninguna">

## Columna vertebral
1. <actividad> — fuente: <contrato §, alcance, ADR, Engram #N>

## Cortes
### Esqueleto — <resultado>
- #<issue> <prefijo> 1: Como <actor>, quiero <acción>, para <beneficio>.
### <Corte> — <resultado>
- #<issue> <prefijo> 2: <en un objetivo técnico: el flujo y su comportamiento en prod>. Requiere: <prefijo> 1
### Cierre — <resultado>

## Spikes
- #<issue> <pregunta>. Límite: <medio día a dos días>. Antes de: <prefijo> <N>.

## Propuestas (decide el dueño)
- <alcance nuevo, con la evidencia de por qué no se vio al mapear>
```
