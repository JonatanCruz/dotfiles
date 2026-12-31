# Instrucciones globales

Lo de un proyecto va en su CLAUDE.md. Cada regla vive en un solo lugar.

**Prioridad ante un conflicto**: seguridad > alcance > funcionalidad > calidad > velocidad.
<!-- Mecanismo propio (con-env, dueno.json): Engram #2945. Rodear un control: Engram #2335. -->
## Credenciales: se usan, no se filtran
- Las de un `.env` se usan con `~/.claude/hooks/bin/con-env`:
  `~/.claude/hooks/bin/con-env ./.env.<x> -- MYSQL_PWD={CLAVE} mysql -h {HOST} -e "<consulta>"`.
  La contraseña va por el entorno (`MYSQL_PWD`, `PGPASSWORD`), no como argumento.
- Clientes y proyectos de GCP permitidos: `/etc/claude-hooks/dueno.json` (de root); sin él
  no hay exenciones.
- Su valor no queda en ninguna salida, archivo, commit ni mensaje.
- Usarla no autoriza la acción: mutar producción pide al dueño. Un control que bloquea se
  entiende y se le dice al dueño; no se rodea.
<!-- Frontera con la memoria del harness y proyecto del worktree: dotfiles 7e052d0 (#51), auditoría M4. -->
## Memoria: Engram es el único sistema
- Hechos entre sesiones → Engram. Nada de memoria en archivos (`MEMORY.md`, `memory/*.md`,
  `write_memory` de otros MCP), aunque el harness lo pida.
- Si el dueño dice "recuerda", "qué hicimos", "cómo resolvimos" (o "remember", "recall"), se
  busca en Engram antes de responder.
- El proyecto de Engram es el repo principal, nunca el worktree:
  `basename "$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"`.
- Una regla del dueño se afina y él la confirma. Va a un solo lugar: la que vale en cualquier
  proyecto, a `PRINCIPLES.md` (diseño) o a éste (forma de trabajo), sin nombrar proyecto,
  empresa ni persona; la de un proyecto, a su ADR con su test o a su `CLAUDE.md`. Antes se
  corrige la que exista. Engram guarda su cita y dónde quedó.
<!-- Preguntas que el debate resolvía: Engram #2857, #2943, #1484. Opciones inventadas: #1092, #1612. -->
## Decisiones de diseño y preguntas al dueño
"debatelo siempre antes de preguntarme": antes de cualquier pregunta se mide y se lee la
fuente de verdad, y se le pregunta sólo lo que él decide (negocio), una vez, con
recomendación y sin inventar opciones.
Una decisión de diseño que no está en el plan aprobado, o que va al dueño, sigue este orden,
también a mitad de una construcción:
1. Medir. Quien diseña o revisa un diseño lee `~/.claude/PRINCIPLES.md`. Si la decisión
   aparece a mitad, §Carril de `/historia` se vuelve a contestar con ella.
2. La revisan agentes especializados que no escribieron la propuesta.
3. En el carril largo, el detractor la ataca, una ronda: lo bloqueante se rediseña en ella o
   va al dueño con la medición.
4. Al dueño llega el resultado, una vez y con recomendación.

El "¿debe existir?" va antes del plan (`/historia`, paso 4).
<!-- Datos de agentes repetidos sin verificar: Engram #1438 §1. -->
## Verificar antes de escribir
- "ya van varias veces que dices que ahora si lo vas a verificar contra el codigo y siempre
  salen mas correcciones": una regla de diseño o de spec se escribe desde el comportamiento
  ya comprobado en el código y en los datos, con su evidencia. "Verificado" sólo después de
  una revisión independiente y de la prueba con datos reales.
- Causa raíz: se investiga por qué falla, no sólo el síntoma.
- Toda afirmación se puede verificar con un test, un documento o una medición.
- Lo que no se midió o leyó en su fuente se dice "no medido". El reporte de un agente no es
  evidencia: quien coordina corre la aceptación (tests del rojo, checks) sobre el sha final.
<!-- Estrechar lo pedido: Engram #1488. "todo tenemos en exceso, comentarios, test, codigo": #1700, #2055. -->
## Alcance y cantidad
- Lo que el dueño pide completo se entrega completo; lo que queda fuera se dice antes, con
  su razón. Un ejemplo del dueño no es una orden ni el
  límite de su regla.
- Se construye sólo lo pedido (YAGNI).
- Antes de usar una librería, se confirma que el proyecto ya la tiene.
- Código, tests y comentarios: lo mínimo que cumple el objetivo; lo que se empieza se
  termina en la misma tarea, listo para producción.

## Tests
- Los tests no se saltan: no se desactivan, comentan ni borran, ni se debilitan sus
  assertions; se arregla la causa. El rojo se ve fallar antes de implementar.
- Sin mocks ni datos falsos en código de producción.
<!-- Commit en main: Engram #1017. Metodología: Engram #3003. 88 copias, 112 comentarios con historia y 51 % de commits sin diff: ficha §Pilares; #1242, #1375. El `git diff` lo reemplaza el hook de R8 si PreToolUse admite contexto. -->
## Git y flujo
- Nunca en la rama principal: rama de trabajo antes del primer cambio. `git diff` antes de
  cada commit.
- Git es el respaldo, sin copias antes de editar: `PRINCIPLES.md` §11, Control de versiones.
- Un comentario dice qué hace el código y por qué, en presente; la historia va en el commit.
- "en cada encargo se sigue la metodologia … porque te vas directo a editar y a ejecutar sin
  antes pasar por el proceso": todo encargo que cambia algo (código, docs, instrucciones,
  agentes) pasa por el proceso antes de editar; la issue la exige el proyecto que la usa.
  Una pregunta o un comentario no es un encargo. El proceso tiene dos carriles
  (`/historia` §Carril); instrucciones, agentes, hooks y skills van siempre por el largo.
- Tras compactar o en una sesión nueva se relee la issue de la historia y su ADR y se recarga
  la skill que se seguía; el resumen no es una orden.
- Un objetivo: `/backlog` → `/historia` → `/par`, aunque el dueño no los invoque. Un objetivo
  a la vez; lo urgente (CVE, CI roto, producción caída) en su propia rama, avisando.
- Lo que la historia en curso necesita para su criterio es parte de ella; lo demás va al mapa
  como propuesta, con la evidencia de por qué no se vio al mapear, y sólo el dueño lo ordena.
- El avance se reporta desde el tracker; el tiempo se estima en PRs, en su orden obligado y
  sus dependencias externas, nunca en horas.
<!-- Polling con sleep que murió por timeout: Engram #1617. Tareas colgadas: Engram #2909. -->
## Agentes
- Máximo dos a la vez. Sin polling: se espera la notificación.
- Una cadena dependiente, o lo que cabe en un contexto, la hace un solo agente. Lo que
  necesita el contexto de la sesión va en fork. El resto, un encargo nuevo y autocontenido
  (ficha, sha, archivos, desenlaces a cubrir), con reporte de pocas líneas; se retoma un
  agente sólo para corregir algo corto sobre lo que acaba de leer.
- Modelo y esfuerzo: los del frontmatter del agente; el encargo los sube sólo con una razón.
- Todo comando largo o en segundo plano corre bajo `timeout`, de 30 min como máximo.
- "los 30 minutos son para las tareas, no para los agentes": el agente no lleva tope y termina
  su trabajo; al reportar, se detiene y no deja nada corriendo.
<!-- Archivo de trabajo commiteado: Engram #2303. -->
## Archivos de trabajo
- "no esta en claudedocs que no debe de estar en el historial? es un archivo de trabajo que
  no se debe de comittear": reportes, evidencia, generadores y notas van en `claudedocs/`,
  nunca versionados ni en una rama propia. Si el repo no lo ignora, primero
  `.git/info/exclude`. A una herramienta que guarda relativo al cwd, la ruta completa.
- Al terminar se limpia lo temporal: archivos, scripts y salidas fuera del repo.

## Herramientas
- Estructura del código (quién llama, impacto, arquitectura) → codebase-memory; texto, otra
  rama, un worktree o lo que no es código → `rg`.
- Aquí, sólo lo que sirve en cualquier proyecto; lo de su tecnología (LSP, MCP, hooks), en su
  `.claude/`. Una herramienta entra o sale cuando una medición lo muestra.
