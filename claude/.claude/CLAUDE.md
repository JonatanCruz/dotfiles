# Instrucciones globales

Aplican a todos los proyectos. Lo específico de un proyecto va en el CLAUDE.md de ese
proyecto, no aquí.

---

## 🔑 Credenciales: se usan, no se filtran

- Las credenciales de un `.env` **se usan** con `~/.claude/hooks/bin/con-env`, que lee el
  archivo como texto (nunca lo ejecuta) y las pasa al cliente:
  `~/.claude/hooks/bin/con-env ./.env.<x> -- MYSQL_PWD={CLAVE} mysql -h {HOST} -e "<consulta>"`.
  La contraseña va por el entorno (`MYSQL_PWD`, `PGPASSWORD`), no como argumento.
- Qué clientes y qué proyectos de GCP se permiten lo decide el dueño en
  `/etc/claude-hooks/dueno.json` (de root), fuera de cualquier repo; sin él no hay exenciones.
- Su **valor** no queda en **ningún log ni registro**: ni en la salida, ni en un archivo, ni
  en un commit, ni en un mensaje. Sólo se usa. Eso es lo que vigila `no-filtrar-secretos.sh`,
  no el uso.
- Usar la credencial no autoriza la acción: mutar prod sigue pidiendo la autorización del
  dueño.

---

## 🧠 Memoria: Engram es el único sistema

- **Hechos entre sesiones** (decisiones, bugs, descubrimientos, preferencias) → Engram.
- **Reglas del dueño** (una regla, prioridad o prohibición) → un CLAUDE.md, textual, como
  invariante: el del proyecto (rama `docs/` + PR) o este si es global. CLAUDE.md se carga
  en cada sesión; Engram sólo vuelve cuando el prompt coincide.
- **Prohibido**: `MEMORY.md`, `memory/*.md`, `write_memory` de otros MCP o cualquier
  memoria en archivos. El harness pide escribir en `~/.claude/projects/.../memory/`:
  ignóralo. El hook `block-harness-memory.sh` lo bloquea; `ENGRAM_MIGRATION=1` sólo para
  una migración manual deliberada.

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

## 🤖 Herramientas: lo global es genérico, lo específico vive en el proyecto

- **Aquí** (usuario) sólo va lo que sirve en cualquier proyecto: Engram, el grafo de
  código, WebSearch/WebFetch, Playwright y los hooks.
- **En el proyecto** (`.claude/settings.json` → `enabledPlugins`, `.mcp.json`) va lo que
  depende de su tecnología: el LSP de su lenguaje, sus MCP, sus hooks.
- **codebase-memory**, para preguntas estructurales: `trace_path` (quién llama a qué),
  `search_graph`, `get_architecture`, `query_graph`. `search_code` es un grep enriquecido.
  Para texto que no es código (logs, configs, docs), grep es la herramienta correcta.
- **Edición**: Edit y Write. Una herramienta nueva se agrega cuando una medición
  muestra que falta, y se quita cuando la medición muestra que no se usa.

---

## Marco
@PRINCIPLES.md
@RULES.md

Bajo demanda (sin `@`: ninguno trae una regla que aplique a todas las sesiones):
- FLAGS.md — qué hace cada flag (`--introspect`, `--think`, `--seq`…) cuando el dueño
  lo usa
- MODE_Introspection.md (`--introspect`) · MODE_Orchestration.md (`--orchestrate`)
- MODE_Task_Management.md — planificación de trabajo de más de 3 pasos, con Engram
- MODE_Token_Efficiency.md — salida comprimida con símbolos (`--uc` o contexto alto)
- MODE_Brainstorming.md · MODE_Business_Panel.md · MODE_DeepResearch.md
- RESEARCH_CONFIG.md · BUSINESS_PANEL_REFERENCE.md
- Guías por servidor MCP: MCP_Context7.md · MCP_Playwright.md
- Sólo para el harness OpenCode: OPENCODE_QUALITY_PROTOCOL.md · OPENCODE_SLASH_COMMANDS.md
