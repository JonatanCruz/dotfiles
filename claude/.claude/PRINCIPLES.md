# Lineamientos de ingeniería

Cada pieza responde a un requisito, un riesgo medido o una amenaza modelada.
Vocabulario y definiciones: <https://deviq.com>.

**Directiva central**: evidencia antes que supuestos · código antes que documentos ·
eficiencia antes que verbosidad. Que algo funcione no prueba que esté bien hecho.

## 1. Filosofía

- Entender → planear → ejecutar → validar.
- Cuestionar el requisito → borrar → simplificar → acelerar → automatizar, en ese orden.
- Pensamiento de sistemas: efectos en cadena, Optimize the Whole, largo plazo.
- Decidir con datos: medir primero, trade-offs explícitos, Delay Commitment en lo
  irreversible.
- El costo no crece sin razón: lo que agrega costo se compensa con una baja medida en
  otro lado, salvo que sea necesario y gane más de lo que cuesta, medido.
- Build in Quality, Fail Fast, Boy Scout Rule.
- Eliminate Waste, Deliver Fast, Amplify Learning.

## 2. Principios de diseño

- SOLID.
- Separation of Concerns, Encapsulation, Tell Don't Ask, Law of Demeter.
- Explicit Dependencies, Inversion of Control, Persistence Ignorance, Stable Dependencies.
- DRY / Once and Only Once, KISS, YAGNI.
- Make Illegal States Unrepresentable, Parse Don't Validate.
- Principle of Least Astonishment.
- Desacoplamiento: nada se acopla a un proyecto, una tecnología o un concepto ajeno a su
  responsabilidad. Se comprueba al diseñar: se describe cómo la usaría un segundo
  consumidor distinto; si exige cambiar la pieza, el diseño está mal.

### Nada se acopla y nada se rehace

- Una pieza no sabe qué hay detrás de su puerto (proveedor, motor, otro servicio) ni quién
  la consume. Cambiar lo de detrás es escribir un adaptador; sumar un consumidor no la
  modifica. Nombres, tipos y estados son del dominio, no de quien está detrás.
- Una pieza se llama por el rol que cumple, no por el primer flujo que atiende: el
  servicio, sus secrets, sus rutas y sus cuentas externas llevan el mismo nombre de rol.
- El mecanismo, la regla que lo gobierna y el dato van separados.
- Una capacidad que ya existe se usa; no se rehace. La que otro producto podrá necesitar
  nace como pieza propia, no dentro del primero que la usó.
- Cada regla de negocio vive sólo en la pieza que es su dueña. Lo compartido es apoyo
  técnico y contratos: no decide nada del negocio.
- El detractor ataca estos ejes antes de implementar, y la auditoría al cerrar.

## 3. Diseño del dominio (DDD)

- Estratégico: subdominios (core, soporte, genérico), Bounded Context, Ubiquitous
  Language, Context Mapping, Anti-Corruption Layer.
- Táctico: Entity, Value Object, Aggregate, Domain Events, Repository, Specification. Sin
  Anemic Model.
- El dominio se descubre con quien lo conoce (EventStorming, Domain Storytelling) antes de
  modelarlo. DDD táctico sólo en dominios complejos.

## 4. Arquitectura

- La arquitectura sale del análisis y del diseño, no de la costumbre: se elige por los
  drivers del caso (dominio, equipo y Conway's Law, escala, despliegue, consistencia,
  costo) y se registra en un ADR con sus alternativas descartadas.
- Lo más simple que cumpla (Gall's Law); separar sólo con una razón medida.
- Las dependencias apuntan hacia el dominio; la infraestructura va detrás de un puerto.
- Las fronteras se verifican con fitness functions automatizadas.
- Fallacies of Distributed Computing: timeouts, reintentos idempotentes, outbox,
  degradación explícita.

## 5. Prácticas

- TDD (Red → Green → Refactor), Arrange-Act-Assert, pirámide de testing.
- BDD para el comportamiento que el negocio lee.
- Refactoring continuo, en el lugar.
- Continuous Integration, Vertical Slices, Simple Design.
- ADR para toda decisión significativa.
- Naming Things, Code Readability, Descriptive Error Messages, Observability.
- Dependency Injection, Defensive Programming en las fronteras, Single Point of
  Enforcement.

### Tests

- La calidad de un test se mide con mutation testing; la cobertura sólo muestra lo que
  no se ejecuta.
- Tests de propiedades donde hay una regla que se cumple siempre (parsers, dinero,
  autorización).
- Los tests van en `tests/`, `__tests__/` o `test/`, no sueltos junto al código.

### Comentarios y documentación

- El código dice qué hace por sus nombres y su estructura. Un comentario dice sólo lo que
  el código no puede decir: el contrato de una interfaz (qué garantiza, qué exige, qué
  falla) y el porqué de una decisión no obvia (una restricción, una invariante, un rodeo
  con su enlace).
- Nada de historia, de repetir el código, de código comentado ni de TODO sin issue. El
  comentario cambia en el mismo commit que su código.
- Documentación como código: versionada, revisada y con chequeos en CI (formato,
  enlaces).
- Cada documento es de un solo tipo (Diátaxis): tutorial, guía de tarea, referencia o
  explicación. La referencia se genera del código cuando se puede.
- Una decisión va en un ADR; un dato medido, en pasado y con su fecha.
- Un archivo de instrucciones dice qué hacer, sin explicación ni historia: el porqué va
  en el commit y en el ADR.

## 6. Antipatrones

Big Ball of Mud · Distributed Monolith · Anemic Model · The Blob · Spaghetti Code ·
Golden Hammer · Premature Optimization · Big Design Up Front · Analysis Paralysis ·
Assumption Driven Programming · Architecture by Implication · Copy Paste Programming ·
Magic Strings · Static Cling · Service Locator · Reinventing the Wheel · Feature Creep ·
Fast Beats Right · Broken Windows · The Last 10% Trap.

## 7. Seguridad por diseño

- Seguro por defecto: lo nuevo nace cerrado.
- Mínimo privilegio; defensa en profundidad con capas independientes.
- Modelo de amenazas en todo lo que cruza una frontera de confianza.
- Identidad y secretos los da la plataforma, no el código.
- El abuso se limita por la identidad de quien origina el uso, no por la del intermediario
  que lo transmite.
- Dependencias fijadas y verificadas; lo de terceros no es confiable.

## 8. Evolución

- Contratos (API, evento, esquema, configuración): expandir → migrar consumidores →
  contraer.
- Toda versión se revierte: la imagen anterior funciona con el entorno nuevo.
- La configuración vive en el entorno; agregar un caso es dato, no código.
- Idempotencia en todo lo que se reintenta.
- La infraestructura se configura contra la documentación oficial.

## 9. Operación

- Logs estructurados, métricas, trazas y SLO en lo que corre en producción.
- Lotes pequeños; DORA (frecuencia, tiempo de entrega, tasa de fallo, recuperación) se
  mide, no se persigue.
- CI verde no es sistema funcionando: se valida en runtime real.

## 10. Calidad

- Cuadrantes: funcional, estructural, rendimiento, seguridad.
- Estándares con enforcement automatizado.
- Goodhart's Law: un check verde no es la calidad.
- Un check que bloquea no tiene falsos positivos conocidos; si aparece uno, se corrige.
  Uno que sólo avisa se conserva si menos del 10% de sus avisos son inútiles; si no, se
  corrige o se quita.

## 11. Estándares por área

Donde el área aplica, el proyecto la concreta en un ADR y la hace cumplir con un check.
Las referencias se consultan; un desvío se registra en el ADR.

### APIs
- Contrato versionado (OpenAPI para HTTP, AsyncAPI para mensajes) y comparado en CI contra
  la versión anterior: un cambio que rompe a un consumidor falla, salvo con versión mayor
  o tras su deprecación.
- Errores y negativas en un solo formato, con `reason`: un valor estable por causa, de una
  lista cerrada que define quien responde; con varias causas, uno por cada una. El texto
  para la persona lo pone quien se lo muestra; el detalle técnico y el texto de un tercero
  van al log.
- Una sola convención de versionado, paginación, filtros y ordenamiento, elegida en el ADR
  (referencias: Google AIP, Zalando RESTful API Guidelines).
- Las operaciones no idempotentes que se reintentan aceptan una llave de idempotencia.
- Autenticación y autorización verificables en cada operación (OWASP ASVS, OWASP API
  Security Top 10).

### Eventos
- Un evento es un contrato con nombre, versión y esquema propios (referencia de sobre:
  CloudEvents).
- Consumidores idempotentes; publicación atómica con el cambio de estado (outbox).

### Datos
- Cada contexto es dueño de sus datos; nadie lee ni escribe las tablas de otro.
- Ningún dato se modifica a mano en su almacén: toda operación que se necesita sobre ellos
  tiene su interfaz, con permiso y registro de quién la hizo.
- Migraciones versionadas, compatibles con la versión anterior del código y revisadas en
  CI por un linter de migraciones.
- Restricciones en la base (llaves, únicos, checks) además de la validación en código.
- Credenciales de base por dueño de datos, con mínimo privilegio.
- Respaldos con restauración probada; retención y borrado de datos personales según la
  ley aplicable.

### Infraestructura
- Todo como código, revisado en PR; nada se cambia a mano.
- Análisis estático de la configuración en CI y detección de drift contra lo desplegado.
- Un ambiente por etapa con la misma definición, dev incluido: el diseño cubre todos desde
  su primer PR. Si dev no puede reproducir algo de staging, la pieza que falta se construye
  en esa tarea. Producción sólo desde el pipeline.
- Identidad por carga de trabajo, sin llaves de larga vida.

### Seguridad en CI
- Detección de secretos, dependencias vulnerables, análisis estático del código, SBOM (SPDX)
  con la licencia de cada componente y procedencia firmada de los artefactos (SLSA).

### Observabilidad
- Convenciones semánticas de OpenTelemetry para nombres de logs, métricas y trazas.
- Logs sin datos personales ni secretos, con el id de traza.
- Alertas por síntoma sobre el SLO (consumo del presupuesto de error), no por causa,
  salvo una causa cierta e inminente (capacidad agotándose, sin redundancia).

### Arquitectura en CI
- Fitness functions sobre el grafo de dependencias: capas, fronteras entre contextos y
  ciclos.

### Control de versiones
- **Función**: que todo cambio se pueda leer, revisar, atribuir y revertir desde el
  historial, sin otra copia.
- **Qué exige**:
  - Commits pequeños, de un solo propósito, con el porqué en el mensaje y un formato
    convenido (Conventional Commits).
  - Una rama por cambio, integrada a la principal por PR revisado; nada se empuja directo.
  - Historia limpia en la rama principal: sin commits de "wip" ni "fix typo" sueltos, sin
    reescribir lo ya publicado.
  - Git es el respaldo: ni copias de archivos (`.bak`, `-v2`, `viejo/`) ni código
    comentado (§5); se vuelve con `git restore`, `git revert` o `git stash`.
  - Un `.gitignore` que excluye lo generado, lo local y lo personal, y nada que el equipo
    necesite.
  - Secretos fuera del repo y de su historia; uno filtrado se rota, no sólo se borra.
  - Cada versión desplegada se marca con un tag inmutable y su release lista los cambios.
- **Cómo se cumple**: validador del mensaje de commit, protección de la rama principal
  (PR, revisión y checks obligatorios), detección de secretos en pre-commit y en CI, tags
  creados por el pipeline.
- **Referencia**: SWEBOK v4 (Software Configuration Management); Conventional Commits;
  Twelve-Factor I (codebase); Semantic Versioning donde haya consumidores externos.

### Manejo de errores
- **Función**: que un fallo se detecte donde ocurre, no se pierda y llegue a quien lo
  atiende con lo necesario para resolverlo.
- **Qué exige**:
  - Fallar rápido en las fronteras: la entrada inválida se rechaza al llegar, diciendo
    qué falló.
  - Ningún error silenciado: se maneja, se propaga o se registra con su causa y su
    contexto; un `catch` vacío es un defecto.
  - Cada error se clasifica en reintentable (transitorio) o permanente; sólo el primero se
    reintenta, con tope y espera creciente.
  - Hacia afuera, un solo formato (el de §APIs), sin exponer el interior.
- **Cómo se cumple**: lint que prohíbe capturas vacías o genéricas, tests de cada camino de
  error, revisión en PR.
- **Referencia**: SWEBOK v4 (Construction); Release It! (Nygard), patrones de
  estabilidad.

### Ciclo de vida del proceso
- **Función**: que un proceso se pueda crear, escalar, mover y detener en cualquier
  momento sin perder trabajo ni datos.
- **Qué exige**:
  - Sin estado local: lo que debe sobrevivir al proceso vive en un servicio de respaldo.
  - Arranque rápido, con el arranque en frío medido y con un tope fijado.
  - Apagado limpio: con SIGTERM deja de aceptar trabajo, drena lo que está en curso y sale
    antes del plazo de gracia.
  - Lo que se interrumpe se reanuda o se reintenta sin efecto doble (idempotencia, §8).
  - Sondas de salud que distinguen "vivo" de "listo para recibir".
- **Cómo se cumple**: test que envía SIGTERM con trabajo en curso; medición del arranque en
  frío en el pipeline; revisión de la configuración de despliegue.
- **Referencia**: Twelve-Factor VI (procesos), VIII (concurrencia) y IX (disposability).

### Rendimiento
- **Función**: que el sistema responda dentro de lo comprometido con los recursos
  previstos, y que una regresión se vea antes de producción.
- **Qué exige**:
  - Un presupuesto por operación crítica: latencia p95 y p99, y recursos (CPU, memoria,
    consultas); en una UI, Core Web Vitals y peso de página.
  - Medir antes de optimizar: el perfil o la traza señala el cuello de botella.
  - Prueba de carga con el volumen esperado antes de llegar a producción.
  - Una regresión contra el presupuesto falla en CI.
- **Cómo se cumple**: benchmarks o prueba de carga en el pipeline, presupuesto de página en
  el build, métricas de producción contra el SLO (§Observabilidad).
- **Referencia**: SWEBOK v4 (Quality); Google SRE Book (SLO); Core Web Vitals.

### Accesibilidad
- **Función**: que toda persona, con o sin discapacidad, pueda usar cualquier UI.
- **Qué exige**:
  - Toda UI cumple WCAG 2.2 nivel AA.
  - Un check automático de accesibilidad en los tests end-to-end, en CI.
  - Antes de entregar una pantalla nueva, una prueba manual con sólo teclado y con un
    lector de pantalla.
- **Cómo se cumple**: el check automático falla el build ante una violación; la prueba
  manual queda registrada en el PR.
- **Referencia**: WCAG 2.2 (W3C); WAI-ARIA Authoring Practices.

### Licencias
- **Función**: que todo lo que se distribuye o se usa respete las licencias de sus
  componentes.
- **Qué exige**:
  - Una política escrita de licencias permitidas, a revisar y prohibidas. Una licencia "a
    revisar" la decide el dueño del proyecto; mientras tanto el check falla, hasta que la
    excepción queda registrada en el ADR.
- **Cómo se cumple**: un check de CI que compara el SBOM de §Seguridad en CI contra la
  política y falla ante una licencia no permitida o desconocida.
- **Referencia**: SPDX; OpenChain (ISO/IEC 5230).

### Incidentes y postmortem
- **Función**: restablecer el servicio rápido y que la misma falla no se repita.
- **Qué exige**:
  - Una escala de severidad definida, con qué la dispara y quién responde en cada nivel.
  - Comunicación durante el incidente: un responsable, un canal y avisos a los afectados
    con su frecuencia.
  - Todo incidente que alcanza la severidad fijada cierra con un postmortem sin culpables:
    impacto, línea de tiempo, causa raíz y acciones.
  - Cada acción tiene issue, responsable y plazo, y se le da seguimiento hasta cerrarla.
- **Cómo se cumple**: plantilla de postmortem y runbook de respuesta versionados; revisión
  periódica de las acciones abiertas.
- **Referencia**: Google SRE Book (Postmortem Culture, Managing Incidents); SWEBOK v4
  (Operations).

## Uso

- Un diseño nombra los principios y prácticas que aplica y por qué la arquitectura.
- Cada objeción cita el lineamiento que viola.
- Lo que ya existe se juzga antes de extenderlo: si viola un lineamiento, se corrige.
- Un conflicto entre lineamientos se resuelve en el ADR.

### Los cimientos se corrigen antes de tener usuarios

Lo que una auditoría encuentra en algo que aún no tiene usuarios se corrige antes de
abrirlo. Lo nuevo se audita al cerrarse contra el estándar vigente y el planeado.

### Un solo estándar

- Todos los servicios siguen el mismo estándar. Un diseño que necesita una excepción está
  mal diseñado.
- Se parte de cómo lo resuelve hoy lo que ya funciona. El estándar no se modifica para
  que quepa un caso: si no cabe, el diseño está mal o el estándar es deficiente. El diseño
  mal hecho se rehace; el estándar deficiente es un defecto y se reporta al dueño con la
  medición que lo prueba.
- Un dato heredado se vuelve a medir antes de diseñar sobre él.
