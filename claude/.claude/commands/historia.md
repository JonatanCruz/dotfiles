---
name: historia
description: "Refina UNA historia del mapa justo antes de construirla: mide lo que toca, decide su carril (largo o corto) y si debe existir, ≤3 criterios Dado/Cuando/Entonces con el de producción al final, plan de ≤5 puntos y Fuera de alcance, para aprobación del dueño."
---

# Historia

Se refina una sola historia, justo antes de construirla. Tú propones; el dueño decide. Las
reglas del flujo están en el `CLAUDE.md` global §Git y flujo. Antes del plan, lee
`~/.claude/PRINCIPLES.md`.

## Pasos

1. **Lee la historia** y su lugar en el mapa (la descripción del milestone), la memoria del
   proyecto sobre lo que toca (`CLAUDE.md` global §Memoria), las instrucciones del proyecto
   (CLAUDE.md y los ADR que toca) y el código actual.
2. **Mide lo que la historia afecta**, con citas `ruta:línea` (§Formato), y cada regla de
   negocio que aplica, con su fuente. No lo supongas.
3. **Carril** (§Carril): escríbelo en la issue con la pregunta que lo decidió.
4. **¿Debe existir?** Si la historia renombra, mueve, migra, configura o mejora algo que
   existe, mide su uso (llamadas, ejecuciones, consumidores), con el comando que lo mide.
   No lo juzgas tú: lo juzga el detractor en el carril largo y el revisor en el corto, con
   un encargo nuevo que le da el objeto (la ruta y el sha de ese algo, y el uso medido con
   su comando), no la historia ni tu resumen. Su veredicto va en la issue, con quién juzgó.
   Si es borrar, la historia no se construye; se propone borrarlo.
5. **Criterios de aceptación** en Dado/Cuando/Entonces. Dicen *qué* se obtiene, nunca
   *cómo*. El último es siempre el de producción: la historia termina cuando funciona en
   producción, no cuando se mergea.
6. **Más de 3 criterios: evalúa partir.** Prefiere la partición que deja una parte que se
   pueda posponer o descartar. Si una parte no puede entregarse sola, no es una partición:
   son tareas de la misma historia.
7. **Si no se pueden escribir criterios por falta de conocimiento**, propón un spike antes
   de la historia; sus criterios son las preguntas que responde.
8. **Plan de 5 puntos como máximo**, sin código. Dice cómo atraviesa las capas y los
   ambientes. Lo que decide de diseño sigue el `CLAUDE.md` global §Decisiones de diseño;
   los pasos 9 a 11 dicen qué deja cada revisión en la ficha.
9. **Especialistas** sobre el plan, sólo en el carril largo: los de lo que toca, en una sola
   pasada. Lo que cambian va a la ficha y sus tipos a `Especialistas:`. `ninguno` sólo vale
   si el plan no decide diseño. El rediseño que sale del contrapeso no repite este paso.
10. **Contrapeso**, sólo en el carril largo: el detractor, sobre la issue. Su veredicto va
    en `## Contrapeso` con una fila por objeción y su resultado: `aceptada` (cambió algo o
    abrió una propuesta) o `descartada` (no se sostuvo con la evidencia). De esa columna
    sale el tercer número del cierre (`/par` §4).
11. **Muéstrale la ficha al dueño, con `## Reglas y lineamientos`, y espera su aprobación.**
    Él decide el negocio; lo técnico llega decidido.

## Carril

Todo encargo que cambia algo va por uno de dos carriles. Se decide con el cambio previsto,
antes de los criterios, contestando en orden; el primer **sí** lo manda al largo:

1. ¿Cambia instrucciones, agentes, hooks o skills (un `CLAUDE.md`, `PRINCIPLES.md`,
   `.claude/**`, un output style, un comando), o las reglas y controles del proyecto
   fuera de `.claude/**`: ADR, documentos de proyecto, CI y workflows, hooks del proyecto
   (por ejemplo `scripts/hooks/`)?
2. ¿Agrega un concepto del dominio o una pieza nueva?
3. ¿Cambia un contrato entre piezas: API, evento, esquema, o un nombre o valor de
   configuración que otra pieza lee (un workflow, un scheduler, otro servicio)?
4. ¿Cambia cómo se calcula, mueve o registra dinero?
5. ¿Cambia identidad, autenticación o permisos?
6. ¿Es irreversible: un dato, una migración, un contrato público, un borrado?
7. ¿Agrega o agranda algo que se cobra en la nube?

- Una dependencia se juzga por lo que cambia su versión nueva, leído en sus notas de
  versión, en el código que la usa: si eso contesta sí a alguna pregunta, es largo.
- Una pregunta que no se puede contestar con lo medido se contesta **sí**.
- Todo **no**: carril corto. El revisor puede subirlo a largo; nadie lo baja.

| | Largo | Corto |
| --- | --- | --- |
| Issue | Ficha completa (§Formato) | Requisito medido, cambio y cómo se verifica |
| ¿Debe existir? | Lo juzga el detractor | Lo juzga el revisor |
| Especialistas | Una pasada sobre el plan | No, salvo una decisión de diseño (`CLAUDE.md` global §Decisiones de diseño) |
| Contrapeso (detractor) | Una ronda | No |
| Tests | Lista aprobada y rojo antes del verde (`/par`) | Los existentes son la red; si cambia un comportamiento, su test se ve fallar antes del cambio |
| Revisión independiente, con el objeto | Sí | Sí |
| Runtime y PR | Sí | Sí |

Ejemplos:

| Encargo | Decide | Carril |
| --- | --- | --- |
| Renombrar un job programado cuyo nombre leen el pipeline de deploy y el scheduler | 3 | Largo, y su "¿debe existir?" va antes del renombre: renombrar lo que después se borra es trabajo que se deshace |
| Cambiar el `CLAUDE.md` global o la definición de un agente | 1 | Largo |
| Subir una dependencia dentro de su versión mayor por un aviso de seguridad, cuando sus notas de versión sólo cambian algo que el código de producción no usa | 1-7 no | Corto; la red son los tests de integración de quien la usa |

## Reglas

- **No inventes requisitos.** Si falta información, pregunta.
- **Lo más simple que cumpla los criterios.** Nada "para el futuro".
- **Sugiere, no decidas.** Un patrón sólo se sugiere con una señal concreta en el código.

## Formato (bloque para la issue)

```markdown
Carril: <largo | corto> — <la pregunta que lo decidió, o "1-7 no">
Base: <sha del commit contra el que se escriben las citas>
Nuevos: <rutas que la historia crea, separadas por comas; sin la línea si no hay>
¿Debe existir?: <veredicto, quién lo juzgó y el uso medido con su comando, o "no toca algo existente">
Especialistas: <tipos de agente que revisaron el plan, o "ninguno: el plan no decide diseño"; sin la línea en el carril corto>

## Historia
Como <actor>, quiero <acción>, para <beneficio>.
<en un objetivo técnico: el flujo y su comportamiento nuevo en producción, sin actor>

## Reglas y lineamientos
| Regla | Fuente | Qué falla si se rompe | Hoy |
| --- | --- | --- | --- |
| <regla> | <ADR, contrato §, PRINCIPLES §> | <test, check o criterio; o "sin vigilar"> | <descripción con su evidencia: una cita, un comando con su resultado, o "nuevo"> |

<una fila por cada "sí" del carril, cada regla de negocio y el ADR que se implementa, juzgado
contra las reglas de hoy; la regla que sólo está en la memoria va antes a su lugar>

## Criterios de aceptación
- [ ] Dado <contexto>, cuando <acción>, entonces <resultado>.
- [ ] ...
- [ ] Dado producción, cuando <acción>, entonces <resultado observable>.

## Plan
- ...

## Fuera de alcance
- <lo que no entra, para que no se cuele>

## Contrapeso
| # | Objeción | Resultado | Qué cambió o por qué se descartó |
| --- | --- | --- | --- |
| 1 | <objeción> | <aceptada | descartada> | <...> |

## Sugerencias (decide el dueño)
- <opcional>
```

Una cita es `ruta:línea`, `ruta:a-b` o `ruta:a,b`, entre comillas invertidas, con la ruta
desde la raíz del repo y un «fragmento» opcional justo después, que aparece en esas líneas
del sha de `Base:`.
