# Instrucciones globales

Lo específico de un proyecto va en su CLAUDE.md.

---

## 🔑 Credenciales: se usan, no se filtran

- Las credenciales de un `.env` **se usan** con `~/.claude/hooks/bin/con-env`:
  `~/.claude/hooks/bin/con-env ./.env.<x> -- MYSQL_PWD={CLAVE} mysql -h {HOST} -e "<consulta>"`.
  La contraseña va por el entorno (`MYSQL_PWD`, `PGPASSWORD`), no como argumento.
- Clientes y proyectos de GCP permitidos: `/etc/claude-hooks/dueno.json` (de root); sin él
  no hay exenciones.
- Su **valor** no queda en **ningún log ni registro**: ni en la salida, ni en un archivo, ni
  en un commit, ni en un mensaje. Sólo se usa.
- Usar la credencial no autoriza la acción: mutar prod sigue pidiendo la autorización del
  dueño.

---

## 🧠 Memoria: Engram es el único sistema

- **Hechos entre sesiones** (decisiones, bugs, descubrimientos, preferencias) → Engram.
- **Reglas del dueño** → un CLAUDE.md sólo cuando el dueño pide que quede como regla:
  textual, como invariante, en el del proyecto (rama `docs/` + PR) o en este si es global.
  Lo demás que dice en la conversación es una instrucción del turno, no una regla.
- **Prohibido**: `MEMORY.md`, `memory/*.md`, `write_memory` de otros MCP o cualquier
  memoria en archivos, aunque el harness lo pida. `ENGRAM_MIGRATION=1` sólo para una
  migración manual deliberada.

### Cuándo guardar (`mem_save`)
Justo después de: un bug resuelto, una decisión de arquitectura o diseño, un descubrimiento
no obvio, un cambio de configuración, un patrón establecido, una preferencia del dueño.

```
title: Verbo + qué (corto, buscable)
type: bugfix | decision | architecture | discovery | pattern | config | preference
scope: project (default) | personal
topic_key: clave estable para temas que evolucionan (p. ej. "architecture/lsp-setup")
content:
  **What**: una oración
  **Why**: motivo
  **Where**: archivos o rutas
  **Learned**: casos límite, sorpresas
```
Reutiliza el mismo `topic_key` para actualizar un tema (`mem_suggest_topic_key` si dudas).

### Cuándo buscar
Si el dueño dice "recuerda", "qué hicimos", "cómo resolvimos" (o "remember", "recall"), y
de forma proactiva al empezar trabajo que pueda solaparse con sesiones previas:
`mem_context` → `mem_search` → `mem_get_observation`.

### Sesión
- **Inicio**: `mem_session_start(project="<repo>", directory="<cwd>")`, donde `<repo>` es la
  carpeta del repo PRINCIPAL, nunca la del worktree:
  `basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"`.
- Justo después: `mem_context` del proyecto, antes de la primera acción.
- **Fin, o antes de decir "listo"**: `mem_session_summary` con Goal / Discoveries /
  Accomplished / Next Steps / Relevant Files.
- **Tras una compactación**: `mem_session_summary` con lo compactado, luego `mem_context`,
  y sólo entonces seguir.

---

## 🗣️ Cómo se le habla al dueño

- "no seas amable y se directo ... se critico y directo, nada de dar explicaciones que no
  te pedi, es lo que se va a hacer y lo que no y ya": sin cortesías ni suavizar un error.
  Se dice qué se hace y qué no. El porqué, sólo si lo pide.

---

## 🗣️ Antes de preguntar al dueño

- "debatelo siempre antes de preguntarme": toda decisión o validación de diseño pasa
  primero por un debate con agentes especializados, con evidencia. Al dueño sólo llega
  el resultado y lo que de verdad es suyo (negocio), nunca una pregunta que el debate
  podía resolver.

---

## 🔎 Verificar antes de escribir, no después

- "ya van varias veces que dices que ahora si lo vas a verificar contra el codigo y siempre
  salen mas correcciones": una regla de diseño o de spec se escribe a partir del
  comportamiento ya comprobado en el código y en los datos (con su evidencia), nunca se
  escribe primero y se manda a verificar después. No se dice "verificado" hasta que una
  revisión independiente y la prueba con datos reales salen limpias.

---

## 📁 Archivos de trabajo: claudedocs, nunca en el historial

- "no esta en claudedocs que no debe de estar en el historial? es un archivo de trabajo
  que no se debe de comittear": reportes, evidencia, generadores y notas de una
  investigación van en `claudedocs/` del proyecto, nunca en `docs/` ni en otra ruta
  versionada, y nunca en una rama propia. Si el repo no ignora `claudedocs/`, se agrega
  a `.git/info/exclude` antes de escribir ahí.

---

## 🤖 Herramientas: lo global es genérico, lo específico vive en el proyecto

- **Aquí** (usuario) sólo va lo que sirve en cualquier proyecto: Engram, el grafo de
  código, WebSearch/WebFetch, Playwright y los hooks.
- **En el proyecto** (`.claude/settings.json` → `enabledPlugins`, `.mcp.json`) va lo que
  depende de su tecnología: el LSP de su lenguaje, sus MCP, sus hooks.
- **codebase-memory** para preguntas estructurales: `trace_path`, `search_graph`,
  `get_architecture`, `query_graph`. Grep para texto que no es código.
- **Edición**: Edit y Write. Una herramienta nueva se agrega cuando una medición
  muestra que falta, y se quita cuando la medición muestra que no se usa.

---

## Marco
@PRINCIPLES.md
@RULES.md

Bajo demanda:
- FLAGS.md — qué hace cada flag (`--introspect`, `--think`, `--seq`…) cuando el dueño
  lo usa
- MODE_Introspection.md (`--introspect`) · MODE_Orchestration.md (`--orchestrate`)
- MODE_Task_Management.md — pasos internos de una historia; el plan de un objetivo va en el tracker (`/backlog`)
- MODE_Token_Efficiency.md — salida comprimida con símbolos (`--uc` o contexto alto)
- MODE_Brainstorming.md · MODE_Business_Panel.md · MODE_DeepResearch.md
- RESEARCH_CONFIG.md · BUSINESS_PANEL_REFERENCE.md
- Guías por servidor MCP: MCP_Context7.md · MCP_Playwright.md
- Sólo para el harness OpenCode: OPENCODE_QUALITY_PROTOCOL.md · OPENCODE_SLASH_COMMANDS.md
