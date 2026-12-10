---
name: historia
description: "Refina UNA historia del backlog: ≤3 criterios Dado/Cuando/Entonces, plan de ≤5 puntos y Fuera de alcance, para aprobación del dueño."
---

# Historia

Se refina una sola historia, justo antes de construirla. Tú propones; el dueño decide.

## Pasos

1. **Lee la historia**, la memoria del proyecto sobre lo que toca (Engram: `mem_search`),
   el código actual y las instrucciones del proyecto (CLAUDE.md, ADR que toca). Mide lo
   que la historia afecta; no lo supongas.
2. **Criterios de aceptación** en Dado/Cuando/Entonces. Dicen *qué* se obtiene, nunca
   *cómo*. El último criterio es siempre el de producción: la historia termina cuando
   funciona en producción, no cuando se mergea.
3. **Más de 3 criterios → se parte.** Entrega las historias nuevas en formato de backlog
   para el tracker y sigue con la primera.
4. **Plan de 5 puntos como máximo**, sin código. Cómo atraviesa las capas y los ambientes.
5. **Contrapeso, sólo si es significativo** (concepto nuevo, contrato entre piezas,
   dinero, identidad, algo irreversible): un detractor que no escribió el plan, **una
   ronda**. Lo bloqueante se rediseña en esa ronda o va al dueño con la medición; no hay
   segunda ronda.
6. **Espera la aprobación del dueño.**

## Reglas

- **No inventes requisitos.** Si falta información, pregunta.
- **Lo más simple que cumpla los criterios.** Nada "para el futuro".
- **Sugiere, no decidas.** Un patrón sólo se sugiere con una señal concreta en el código.

## Formato (bloque para la issue)

```markdown
## Historia
Como <actor>, quiero <acción>, para <beneficio>.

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
