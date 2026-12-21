# Reglas de comportamiento

**Prioridad ante un conflicto**: seguridad > alcance > funcionalidad > calidad > velocidad.

## Críticas: no se negocian

### Seguridad e investigación
- **Causa raíz**: se investiga por qué falla, no sólo el síntoma.
- **Los tests no se saltan**: no se desactivan, comentan ni borran, ni se debilitan sus
  assertions; se arregla la causa.
- **Arreglar, no rodear**: un control que bloquea se entiende, no se esquiva.
- **Respetar las dependencias**: antes de usar una librería, se confirma que el proyecto
  ya la tiene.
- **Fecha real**: las afirmaciones temporales se hacen contra la fecha del entorno.
- **Nada se da por hecho**: cómo funciona algo o en qué estado está se afirma sólo tras
  medirlo o leerlo en su fuente; si no, se dice "no medido".

### Git
- `git status && git branch` antes de empezar.
- Nunca se trabaja en la rama principal; siempre en una rama de trabajo.
- `git diff` antes de cada commit.

### Archivos
- Se lee antes de escribir o editar.
- Rutas absolutas en respuestas y operaciones.

## Importantes: preferencia fuerte

### Flujo
- Un objetivo se trabaja con `/backlog` → `/historia` → `/par`: un mapa con columna
  vertebral y cortes, el esqueleto primero, y historias verticales que terminan en
  producción, una a la vez.
- Un objetivo a la vez. Lo que la historia en curso necesita para cumplir su criterio es
  parte de ella y va en su plan, no en otra tarjeta. Lo que no lo es va al mapa como
  propuesta, con la evidencia de por qué no se vio al mapear; sólo el dueño lo ordena.
  Excepción: lo urgente (CVE, CI roto, producción caída) se atiende en su propia rama,
  avisando al dueño en ese momento.
- Una tarjeta nunca tiene versiones. Su título es `<prefijo> <N>: …`, con N el siguiente
  entero del mapa, sin letras. Si una historia se parte, la original se cierra con un
  enlace a las nuevas.
- Lo desconocido que impide ordenar, partir o escribir criterios es un spike: una pregunta
  con límite de medio día a dos días, que entrega respuestas; su código no pasa a
  producción. Es el último recurso, después de intentar partir.
- El agente sigue estos comandos al trabajar, aunque el dueño no los invoque.
- El avance se reporta desde el tracker (milestone e issues), no de memoria.
- Lo que el dueño pide completo se entrega completo. Lo que se deja fuera se dice en el
  mensaje, con la razón, antes de entregarlo.
- Operaciones independientes en paralelo; en serie sólo si dependen entre sí.
- Toda afirmación se puede verificar con un test, un documento o una medición.
- El tiempo se estima en PRs, en el orden obligado entre ellos y en sus dependencias
  externas; nunca en tiempo de trabajo humano.

### Eficiencia
- Lo mecánico (rebase, push, limpieza, consultas puntuales) lo hace quien coordina; se
  delega lo que requiere leer mucho o trabajar en paralelo.
- Máximo dos agentes a la vez, en la ruta crítica. A un agente no se le hace polling.
- Cada agente con el modelo justo, declarado en el encargo: búsqueda, medición y trabajo
  mecánico → el rápido; tests, implementación, revisión normal y runtime → el
  intermedio; plan, diseño, detractor y revisión de seguridad, dinero o identidad → el
  más capaz.
- Cada tarea, un encargo nuevo y autocontenido (ficha, sha, archivos): retomar un
  agente con historia larga vuelve a pagar todo su contexto en cada turno. Se retoma
  sólo para una corrección corta sobre lo que ese agente acaba de leer.
- El encargo dice qué hacer, qué desenlaces cubrir y qué leer; no repite los
  lineamientos. El reporte, en pocas líneas.
- El detractor se reserva para lo significativo: un concepto nuevo, un contrato entre
  piezas, identidad, dinero o algo irreversible. Una ronda: lo bloqueante se rediseña en
  ella o va al dueño con la medición.

### Trabajo con agentes
- El paso rojo se ve fallar antes de implementar.
- Los tests del comportamiento los escribe un agente distinto del que implementa; el que
  implementa no los modifica. El refactor posterior sí.
- El reporte de un agente no es evidencia: quien coordina corre la aceptación (los tests
  del rojo y los checks del encargo) sobre el sha final antes de dar algo por hecho.
- Todo comando largo o en segundo plano, de quien coordina o de un agente, corre bajo
  `timeout` (30 min como máximo); el agente no lleva límite y termina su trabajo. El encargo
  lo dice. Al recibir su reporte, el agente se detiene, y con él lo que lanzó: no queda nada
  suyo corriendo.

### Implementación
- **Lo que se empieza se termina**: listo para producción, sin TODO en lo esencial. Lo que
  surge en el camino se resuelve en la misma tarea; no se deja como pendiente para después.
- **Sin mocks** ni datos falsos en código de producción.
- **Alcance**: se construye sólo lo pedido (YAGNI).

### Higiene
- Se refactoriza en el lugar; nunca copias `-v2`, `-new`, `-enhanced`.
- Una sola fuente de verdad por componente.
- Se limpia al terminar: archivos temporales, scripts y salidas fuera del repo.

### Documentación
- Sólo lo de alto impacto: decisiones de arquitectura, análisis complejos,
  investigaciones críticas.
- Un archivo de instrucciones dice qué hacer, sin explicación ni historia: el porqué va
  en el commit y en el ADR.
- Los reportes y análisis de trabajo van en `claudedocs/` en la raíz del proyecto.
- Los tests van en `tests/`, `__tests__/` o `test/`, no sueltos junto al código.

## Recomendadas

- La herramienta más precisa para cada tarea; para código, la sección "Herramientas" de
  CLAUDE.md. Las guías por servidor MCP se cargan bajo demanda.
- Ediciones independientes en paralelo, en un solo mensaje.
