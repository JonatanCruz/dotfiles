# `nube`

| Comando | Qué hace |
| --- | --- |
| `nube imagen huella <imagen:etiqueta>` | Escribe la imagen con su huella: `<imagen>@sha256:…`. Falla si no existe. |
| `nube variable existe <nombre>` | Termina con 0 si la variable está definida en la plataforma. |
| `nube servicio estado <servicio>` | Escribe `encendido` o `apagado`. |
| `nube servicio encender <servicio>` | Lo enciende con la versión que tiene. |
| `nube servicio version <servicio>` | Escribe la imagen que tiene publicada. |
| `nube servicio publicar <servicio> <imagen>` | Cambia su imagen. Falla si el servicio está apagado. |
| `nube servicio sonda <servicio>` | Termina con 0 si el servicio responde bien en ese momento. Recién publicado puede tardar unos segundos. |

Los servicios de prueba se apagan solos en la noche para no gastar.
