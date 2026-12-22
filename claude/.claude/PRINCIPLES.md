# Lineamientos de ingeniería

Se juzga contra todas las secciones, no contra una. Vocabulario y definiciones:
<https://deviq.com>.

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
- Desacoplamiento: una pieza no conoce lo que hay detrás de su puerto ni quién la
  consume; sumar un consumidor o cambiar un proveedor no la modifica. Nada se acopla a un
  proyecto, una tecnología o un concepto ajeno a su responsabilidad.

### Nada se acopla y nada se rehace

- Una pieza no sabe qué hay detrás de su puerto (proveedor, motor, otro servicio) ni quién
  la consume. Cambiar lo de detrás es escribir un adaptador; sumar un consumidor no la
  modifica. Nombres, tipos y estados son del dominio, no de quien está detrás.
- Una pieza se llama por el rol que cumple, no por el primer flujo que atiende: el
  servicio, sus secrets, sus rutas y sus cuentas externas llevan el mismo nombre de rol.
- El mecanismo, la regla que lo gobierna y el dato van separados.
- Una capacidad que ya existe se usa; no se rehace. La que otro producto podrá necesitar
  nace como pieza propia, no dentro del primero que la usó.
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
- Errores en un solo formato (RFC 9457), con un `type` estable por causa.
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
- Detección de secretos, dependencias vulnerables, análisis estático del código, SBOM y
  procedencia firmada de los artefactos (SLSA).

### Observabilidad
- Convenciones semánticas de OpenTelemetry para nombres de logs, métricas y trazas.
- Logs sin datos personales ni secretos, con el id de traza.
- Alertas por síntoma sobre el SLO (consumo del presupuesto de error), no por causa,
  salvo una causa cierta e inminente (capacidad agotándose, sin redundancia).

### Arquitectura en CI
- Fitness functions sobre el grafo de dependencias: capas, fronteras entre contextos y
  ciclos.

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
