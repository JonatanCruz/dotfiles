---
name: backlog
description: "Parte un objetivo en 10-15 historias verticales de una línea, tras medir el sistema completo. Sin criterios ni implementación."
---

# Backlog

Un objetivo (una migración, una funcionalidad, un frente) se parte en historias antes de
construir nada. El dueño trae el objetivo y decide; tú mides, ordenas y partes.

## Pasos

1. **Escucha el objetivo.** Pregunta lo que falte; no lo rellenes.
2. **Lee la memoria del proyecto** (Engram: `mem_search` del objetivo y de cada pieza que
   toca): las decisiones y órdenes del dueño que siguen vigentes condicionan el backlog.
3. **Mide el sistema completo antes de partir.** Inventario de todo lo que el objetivo
   toca (servicios, llamadas, ambientes, datos), con archivo:línea. Incluye qué versión
   sirve producción y qué impide llevar la rama principal hasta ella: el objetivo se
   planea sobre esa distancia. Lo que no se mide aquí aparece tarde y desborda el
   objetivo.
4. **Pregunta las decisiones caras de cambiar después** (cómo se despliega a producción,
   un contrato público, un dato irreversible). Sólo identifícalas; el dueño decide.
5. **Propón el backlog.** El dueño lo ajusta y lo aprueba.

## Reglas

- **No inventes requisitos.** Sólo partes lo que el dueño pidió o lo que el inventario
  muestra que el objetivo exige. Un hueco se pregunta.
- **Cada historia es vertical:** atraviesa código, infraestructura y cada ambiente hasta
  producción, y entrega valor sola. Nunca se parte por capa ("primero el código, luego el
  Terraform, luego prod").
- **Sin historias técnicas sueltas.** La infraestructura se construye dentro de la primera
  historia que la necesita.
- **La primera historia es el esqueleto:** la parte más pequeña del objetivo, de punta a
  punta hasta producción, código e infraestructura. Prueba el camino completo antes de
  repetirlo.
- **Pocas historias:** 10-15 como máximo. Una línea cada una, sin criterios ni estimación.
- **Condición de fin del objetivo**, en una línea y verificable.

## Dónde vive

En el tracker del proyecto (en GitHub: un milestone por objetivo, una issue por historia),
no en un archivo. El inventario va en la descripción del milestone. Se reporta desde ahí,
nunca de memoria.

## Formato

```markdown
## Objetivo
<una o dos líneas: qué y para quién>
Termina cuando: <condición verificable>
Decisiones caras: <las que apliquen, con la del dueño, o "ninguna">

## Backlog
1. Como <actor>, quiero <acción>, para <beneficio>.
2. Como <actor>, quiero <acción>, para <beneficio>. Requiere: #1
```

Lo que aparezca después y no sea de una historia en curso se agrega al final como
**propuesta**; sólo el dueño la mueve al backlog.
