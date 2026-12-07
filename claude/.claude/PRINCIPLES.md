# Lineamientos de ingeniería

Aplican a todo proyecto. Son un marco completo: ninguno se aplica solo, y un ejemplo
(SOLID, DDD) nunca es el marco entero. Al diseñar o revisar algo se juzga contra todas las
secciones. Cada proyecto aporta sus datos (alcance, arquitectura elegida, ADR, reglas
locales) en su propio CLAUDE.md; este archivo no nombra ningún proyecto ni tecnología.

Referencia del vocabulario y de cada entrada: <https://deviq.com> (principios, prácticas,
patrones, DDD, antipatrones, leyes, testing, arquitectura). Ante la duda sobre qué
significa un principio, se lee ahí, no se improvisa.

**Directiva central**: evidencia antes que supuestos · código antes que documentos ·
eficiencia antes que verbosidad. Que algo funcione no prueba que esté bien hecho.

## 1. Filosofía

- **Entender → planear → ejecutar → validar.** Primero el problema, después la solución.
- **El algoritmo, en orden**: cuestionar el requisito → borrar → simplificar → acelerar →
  automatizar. Lo más caro es optimizar o automatizar algo que no debía existir.
- **Pensamiento de sistemas**: efectos en cadena, el todo antes que la parte (Optimize the
  Whole), perspectiva de largo plazo.
- **Decidir con datos**: medir primero, trade-offs explícitos (reversibilidad, opciones
  abiertas), riesgo calibrado. Delay Commitment: decidir lo irreversible en el último
  momento responsable.
- **Construir la calidad adentro** (Build in Quality), no inspeccionarla al final. Fail
  Fast. Boy Scout Rule.
- **Eliminar desperdicio** (Eliminate Waste) y entregar en ciclos cortos (Deliver Fast,
  Amplify Learning).

## 2. Principios de diseño

- **SOLID**: responsabilidad única, abierto/cerrado, sustitución de Liskov, segregación de
  interfaces, inversión de dependencias.
- **Separation of Concerns**, **Encapsulation**, **Tell, Don't Ask**, **Law of Demeter**.
- **Explicit Dependencies**, **Inversion of Control**, **Persistence Ignorance**,
  **Stable Dependencies**.
- **DRY / Once and Only Once**, **KISS**, **YAGNI**.
- **Make Illegal States Unrepresentable**, **Parse, Don't Validate**.
- **Principle of Least Astonishment**.
- **Desacoplamiento**: una pieza no conoce lo que hay detrás de su puerto ni quién la
  consume; sumar un consumidor o cambiar un proveedor no modifica la pieza. Nada se acopla
  a un proyecto, una tecnología o un concepto ajeno a su responsabilidad.

## 3. Diseño del dominio (DDD)

- **Estratégico**: dominio y subdominios (core, soporte, genérico), **Bounded Context**,
  **Ubiquitous Language**, **Context Mapping**, **Anti-Corruption Layer** frente a
  modelos ajenos o heredados.
- **Táctico**: Entity, Value Object, Aggregate, Domain Events, Repository, Specification.
  Evitar el **Anemic Model**.
- Descubrir el dominio con quien lo conoce (EventStorming, Domain Storytelling) antes de
  modelarlo. DDD rinde en dominios complejos; en uno simple, es costo sin retorno.

## 4. Arquitectura

- **La arquitectura sale del análisis y del diseño, no de la costumbre.** Monolito,
  monolito modular, microservicios, orientada a eventos, en capas, Clean / puertos y
  adaptadores, Vertical Slice: cada una resuelve un problema distinto y cuesta distinto.
  Se elige por los drivers del caso (dominio, equipo y Conway's Law, escala, despliegue,
  consistencia, costo) y se registra en un **ADR** con sus alternativas descartadas.
- Empezar por lo más simple que cumpla (Gall's Law); separar sólo con una razón medida.
  Un monolito bien modularizado se parte después; un monolito distribuido no se arregla.
- Las dependencias apuntan hacia el dominio; la infraestructura es un detalle detrás de
  un puerto.
- Las fronteras se verifican con **fitness functions** automatizadas (reglas sobre el grafo
  de dependencias), no sólo con revisión.
- Las redes fallan (Fallacies of Distributed Computing): timeouts, reintentos idempotentes,
  outbox, degradación explícita.

## 5. Prácticas

- **TDD**: Red → Green → Refactor. El test primero define el comportamiento; Arrange-Act-
  Assert; pirámide de testing (muchos unitarios, menos de integración, pocos end-to-end).
- **BDD** para el comportamiento que el negocio puede leer.
- **Refactoring** continuo, en el lugar; nunca copias `-v2`.
- **Continuous Integration**, **Vertical Slices**, **Simple Design**.
- **ADR** para toda decisión significativa.
- **Naming Things**, **Code Readability**, **Descriptive Error Messages**, **Observability**.
- **Dependency Injection**, **Defensive Programming** en las fronteras, **Single Point of
  Enforcement**.

## 6. Antipatrones que se rechazan

Big Ball of Mud · Distributed Monolith · Anemic Model · The Blob · Spaghetti Code ·
Golden Hammer · Premature Optimization · Big Design Up Front · Analysis Paralysis ·
Assumption Driven Programming · Architecture by Implication · Copy Paste Programming ·
Magic Strings · Static Cling · Service Locator · Reinventing the Wheel · Feature Creep ·
Fast Beats Right · Broken Windows · The Last 10% Trap.

## 7. Seguridad por diseño

- Seguro por defecto: lo nuevo nace cerrado y se abre con una razón explícita.
- Mínimo privilegio y defensa en profundidad: capas que fallan por causas independientes.
- Modelar amenazas al diseñar lo que cruza una frontera de confianza (datos personales,
  dinero, identidad, superficie pública).
- Identidad y secretos los da la plataforma, no el código; un secreto nunca se escribe en
  un log, un commit ni un mensaje.
- Cadena de suministro: dependencias fijadas y verificadas; lo de terceros se trata como
  no confiable.

## 8. Evolución

- Todo contrato (API, evento, esquema, configuración) cambia de forma compatible:
  expandir → migrar consumidores → contraer. Nunca un cambio que rompa a quien ya
  consume.
- Toda versión se puede revertir: el rollback a la imagen anterior con el entorno nuevo
  tiene que seguir funcionando.
- La configuración vive en el entorno, no en el código; agregar un caso es dato, no
  código.
- Operaciones idempotentes en todo lo que se reintenta.
- La infraestructura se configura contra la documentación oficial, no de memoria.

## 9. Operación

- Lo que corre en producción se observa: logs estructurados, métricas, trazas y
  objetivos de servicio (SLO) medibles.
- Lotes pequeños y entrega continua; la salud del proceso se mide (frecuencia de
  despliegue, tiempo de entrega, tasa de fallo, tiempo de recuperación), sin convertir
  la medida en objetivo.
- Lo que no corre en runtime real no está validado: CI verde no es sistema funcionando.

## 10. Calidad

- Cuatro cuadrantes: **funcional**, **estructural**, **rendimiento**, **seguridad**.
- Estándares con enforcement automatizado y medidas preventivas; diseño centrado en las
  personas.
- Una métrica usada como objetivo deja de medir (Goodhart's Law): un check verde no es la
  calidad.

## Cómo se usa

- **Al diseñar**: el diseño nombra qué principios y prácticas aplica y por qué la
  arquitectura elegida.
- **Al revisar o contrapesar**: cada objeción cita el lineamiento violado de este archivo
  o de las reglas del proyecto. Lo que ya existe se juzga igual antes de extenderlo: si
  viola un lineamiento, se corrige, no se extiende.
- Un conflicto entre lineamientos se resuelve explícitamente, en el ADR, no en silencio.
