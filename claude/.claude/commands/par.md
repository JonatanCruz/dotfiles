---
name: par
description: "Construye una historia aprobada con los tests primero: lista aprobada, un test rojo a la vez en dinero, parsers e invariantes, todos vistos fallar antes de implementar en lo demás; se detiene en condiciones fijas y cierra con tres métricas."
---

# Par

El agente construye; el dueño navega. Una historia a la vez. Antes de la lista de tests,
lee `~/.claude/PRINCIPLES.md` §5 (Prácticas).

## 1. Revisión

- Lee la historia aprobada: criterios, plan y Fuera de alcance.
- Contrasta el plan con el código actual. Si algo ya no encaja, dilo antes de empezar.

## 2. Lista de tests

- De los criterios sale **la lista de tests: sólo nombres**, cada uno con el nivel al que se
  prueba (el más alto práctico). Lo que no se automatiza se marca **verificación manual**.
- El dueño aprueba la lista: es la especificación.
- Los tests del comportamiento los escribe un agente distinto del que implementa; el que
  implementa no los modifica. El refactor posterior sí. La separación se paga a propósito:
  cada agente nuevo paga su arranque y no comparte caché, y se acepta por la independencia,
  no por ahorro.

## 3. Ciclo

El ciclo depende de lo que la historia toca:

- **Dinero, parsers y reglas invariantes: TDD estricto.** Un paso = un test de la lista:
  1. El agente de tests escribe el test.
  2. Se corre y **se ve fallar** (rojo).
  3. El implementador escribe el **código mínimo** que lo hace pasar. Nada que el test no
     exija.
  4. Corre los tests y muestra que pasan (verde).
- **Lo demás: los tests primero.** El agente de tests escribe todos los de la lista; se
  corren y **se ven fallar**, cada uno por la razón que su nombre dice. Después el
  implementador escribe el código mínimo que los pasa, y muestra el verde. Es una práctica
  a medir, no un hecho: la evidencia contra el TDD estricto en el bucle del agente es una
  muestra mínima, de 3 tareas pequeñas con un modelo como juez (Böckeler,
  <https://martinfowler.com/articles/exploring-gen-ai/tdd-in-the-agent-loop.html>). Se
  compara con los tokens y el retrabajo de la revisión cada 10 historias (`/backlog`).
- **Carril corto** (`/historia` §Carril): no hay lista aprobada. La red son los tests
  existentes, en verde antes y después; si el cambio altera un comportamiento, su test se
  ve fallar antes del cambio.

Avanza la lista sin pedir permiso en cada test. Al terminar la historia, o al detenerte,
reporta desde el tracker:

```
✅ <tests en verde> de <total>. <qué hice en una línea> (<archivo:línea>)
Decidí: <juicio tomado, si hubo>
Sigue: <siguiente paso o qué necesito>
```

Lo que aparece en el camino sigue el `CLAUDE.md` global §Git y flujo: si un criterio lo
exige, es de la historia.

### Detente de inmediato si

- Necesitas una decisión de diseño que no está en el plan: sigue el `CLAUDE.md` global
  §Decisiones de diseño.
- Lo que aparece cambia el plan aprobado, o no lo exige ningún criterio.
- Pasar un test exigiría cambiar, saltar o borrar un test.
- Llevas dos intentos sin llegar a verde.
- El paso pasa de ~50 líneas o toca más de 3 archivos: propón partirlo.
- La acción siguiente es irreversible o toca producción sin la autorización del dueño.

### Reglas de los tests

- El valor esperado sale del criterio, **nunca calculado con la misma lógica del código**.
- Se prueba el comportamiento por la interfaz pública.

## 4. Cierre

- Verifica con el dueño los criterios de verificación manual.
- La revisión la hace un contexto nuevo, no quien escribió el código.
- Un refactor se sugiere y se hace sólo en verde, en su propio commit.
- Commits pequeños: funcionalidad y refactor por separado.
- "Terminado" = todos los criterios se cumplen, el de producción incluido, con la
  evidencia (salida de comando o captura) en el PR.
- Al cerrar, un comentario en la issue con los tres números, cada uno con el comando que
  lo produjo (`~/.claude/bin/metricas-historia`). Los tokens salen de las transcripciones,
  no de `/usage`, y se miden antes de que se borren (`cleanupPeriodDays`):

  ```markdown
  ## Métricas
  Carril: <largo | corto>
  - Tokens: entrada <n> · salida <n> · caché leída <n> · caché escrita <n> — `metricas-historia tokens --desde <inicio del hilo, ISO> [--hasta <ISO>]` (la sesión en curso con sus subagentes; `--rama <rama>` deja fuera al coordinador en el checkout principal)
  - PR que deshacen trabajo previo: <N> de <M> — `metricas-historia deshacen <sha de cada PR>`
  - Objeciones del detractor: <A> aceptadas · <D> descartadas — `gh issue view <N> --json body -q .body | metricas-historia objeciones`, o `gh pr view` si ahí va `## Contrapeso` (carril corto: no aplica)
  ```

- Después, el resumen de la sesión va a la memoria del proyecto (`CLAUDE.md` global
  §Memoria) con lo que se hizo, lo descubierto y lo que sigue, y se le dice al dueño que
  haga `/clear`: un hilo por historia. El modelo no puede hacerlo.
