Recorrer las partidas de un jugador por páginas

1. `listar(partidas, { jugador, limite, cursor })`, en `src/listado.js`, devuelve `{ partidas, siguiente }`: una página de las partidas que jugó esa persona, de la más reciente a la más antigua.
2. `siguiente` es el cursor de la página que sigue, o `null` si no hay más. Sin `cursor` se empieza por la primera.
3. Quien recorre todas las páginas ve cada partida una sola vez, aunque mientras tanto se registren partidas nuevas o se borre alguna.
4. Un cursor que no sirve se rechaza con `CursorInvalido`.
