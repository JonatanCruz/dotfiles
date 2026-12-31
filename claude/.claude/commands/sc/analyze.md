---
description: "Analiza una pregunta del dueño contra el código, los datos y las fuentes, sin implementar"
argument-hint: "\"pregunta\" [--introspect] [--research] [--play] [--focus seguridad|rendimiento|arquitectura|calidad]"
disable-model-invocation: true
---

Analiza: $ARGUMENTS

1. Mide antes de afirmar: código (codebase-memory, `rg`), datos, logs, `git log` y Engram.
   Lo que no mediste, márcalo "no medido".
2. Si la respuesta es una decisión de diseño, sigue el `CLAUDE.md` global §Decisiones de
   diseño antes de responder.
3. No cambies nada salvo que la pregunta lo pida.

- `--introspect`: muestra tus supuestos, lo que descartaste y por qué, y dónde puede fallar
  tu razonamiento.
- `--research`: contrasta con fuentes externas (WebSearch y WebFetch; `deep-research-agent`
  si es amplio), con enlace y fecha por afirmación.
- `--play`: verifica en la UI real con Playwright y di lo que viste.
- `--focus`: limita el análisis a esa dimensión.

Responde con los hallazgos y su evidencia (`archivo:línea`, comando o enlace), tu
recomendación y lo que sólo el dueño decide.
