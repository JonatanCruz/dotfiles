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

### Tests

- El paso rojo se verifica: el test se ve fallar antes de implementar.
- Quien escribe los tests no es quien implementa; quien implementa no los modifica.
- Un cambio no quita ni debilita assertions, ni salta tests, sin decirlo en el PR.
- La calidad de un test se mide con mutation testing, no con cobertura.
- Tests de propiedades donde hay una regla que se cumple siempre (parsers, dinero,
  autorización).
- Refactoring continuo, en el lugar.
- Continuous Integration, Vertical Slices, Simple Design.
- ADR para toda decisión significativa.
- Naming Things, Code Readability, Descriptive Error Messages, Observability.
- Dependency Injection, Defensive Programming en las fronteras, Single Point of
  Enforcement.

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

## Uso

- Un diseño nombra los principios y prácticas que aplica y por qué la arquitectura.
- Cada objeción cita el lineamiento que viola.
- Lo que ya existe se juzga antes de extenderlo: si viola un lineamiento, se corrige.
- Un conflicto entre lineamientos se resuelve en el ADR.
