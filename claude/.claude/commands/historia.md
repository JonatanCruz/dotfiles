---
name: historia
description: "Refina UNA historia del mapa justo antes de construirla: mide lo que toca, ≤3 criterios Dado/Cuando/Entonces con el de producción al final, plan de ≤5 puntos y Fuera de alcance, para aprobación del dueño."
---

# Historia

Se refina una sola historia, justo antes de construirla. Tú propones; el dueño decide. Las
reglas del flujo están en el `CLAUDE.md` global §Git y flujo. Antes del plan, lee
`~/.claude/PRINCIPLES.md` y nombra los principios que aplica.

## Pasos

1. **Lee la historia** y su lugar en el mapa (la descripción del milestone), la memoria del
   proyecto sobre lo que toca (Engram: `mem_search`), las instrucciones del proyecto
   (CLAUDE.md y los ADR que toca) y el código actual.
2. **Mide lo que la historia afecta**, con `archivo:línea`, y cada regla de negocio que
   aplica, con su fuente. No lo supongas.
3. **Criterios de aceptación** en Dado/Cuando/Entonces. Dicen *qué* se obtiene, nunca
   *cómo*. El último es siempre el de producción: la historia termina cuando funciona en
   producción, no cuando se mergea.
4. **Más de 3 criterios: evalúa partir.** Prefiere la partición que deja una parte que se
   pueda posponer o descartar. Si una parte no puede entregarse sola, no es una partición:
   son tareas de la misma historia.
5. **Si no se pueden escribir criterios por falta de conocimiento**, propón un spike antes
   de la historia; sus criterios son las preguntas que responde.
6. **Plan de 5 puntos como máximo**, sin código. Dice cómo atraviesa las capas y los
   ambientes.
7. **Contrapeso** según el `CLAUDE.md` global §Agentes: sólo si es significativo, una ronda.
8. **Espera la aprobación del dueño.**

## Reglas

- **No inventes requisitos.** Si falta información, pregunta.
- **Lo más simple que cumpla los criterios.** Nada "para el futuro".
- **Sugiere, no decidas.** Un patrón sólo se sugiere con una señal concreta en el código.

## Formato (bloque para la issue)

```markdown
## Historia
Como <actor>, quiero <acción>, para <beneficio>.
<en un objetivo técnico: el flujo y su comportamiento nuevo en producción, sin actor>

## Reglas de negocio
- <regla> — fuente: <contrato §, ADR, Engram #N>; código: <archivo:línea>

## Criterios de aceptación
- [ ] Dado <contexto>, cuando <acción>, entonces <resultado>.
- [ ] ...
- [ ] Dado producción, cuando <acción>, entonces <resultado observable>.

## Plan
- ...

## Fuera de alcance
- <lo que no entra, para que no se cuele>

## Sugerencias (decide el dueño)
- <opcional>
```
