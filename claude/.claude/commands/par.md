---
name: par
description: "Construye una historia aprobada con TDD: lista de tests aprobada, un test rojo → código mínimo → verde, y se detiene en condiciones fijas."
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

Un paso = un test de la lista:

1. El agente de tests escribe el test.
2. Se corre y **se ve fallar** (rojo).
3. El implementador escribe el **código mínimo** que lo hace pasar. Nada que el test no
   exija.
4. Corre los tests y muestra que pasan (verde).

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

- Necesitas una decisión de diseño que no está en el plan.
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
- Al cerrar, `mem_session_summary` con lo que se hizo, lo descubierto y lo que sigue.
