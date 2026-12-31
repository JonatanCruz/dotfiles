# 0002. El núcleo no conoce servicios externos

Lo que está en `src/nucleo/` recibe por parámetro lo que necesita, como el canal de avisos
(`{ enviar({ asunto, texto }) }`). Cada servicio externo tiene su archivo en
`src/adaptadores/`, y `src/tareas.js` arma las piezas.
