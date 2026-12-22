---
description: "Diseña la solución a un requisito del dueño a partir de lo que ya existe, sin implementar"
argument-hint: "\"requisito\" [--type arquitectura|api|componente|datos] [--introspect] [--research]"
disable-model-invocation: true
---

Diseña: $ARGUMENTS

1. Mide antes de afirmar: código (codebase-memory, `rg`), datos, ADR, `git log` y Engram.
   Lo que no mediste, márcalo "no medido".
2. Parte de cómo lo resuelve hoy lo que ya funciona; lee `~/.claude/PRINCIPLES.md` y nombra
   los principios que aplicas.
3. No implementes.

- `--type`: limita el diseño a esa dimensión.
- `--introspect`: muestra tus supuestos, lo que descartaste y por qué, y dónde puede fallar
  tu razonamiento.
- `--research`: contrasta con fuentes externas (WebSearch y WebFetch; `deep-research-agent`
  si es amplio), con enlace y fecha por afirmación.

Entrega las alternativas con sus trade-offs y la que recomiendas, en forma de ficha
(requisito, lo más simple que lo cumple, de qué flujo existente parte) para `/historia` o un
ADR. Lo del carril largo (`/historia` §Carril) pasa por el detractor antes de entregarlo.
