# Vista decodificada de un comando de bash, para buscar en ella nombres de archivo.
#
#   uso: LC_ALL=C awk -v prosa=<0|1> -f decodificar.awk < comando
#
# Resuelve lo que puede esconder un nombre: escapes (`\x2e`, `\056`, `\u002e`), `\`,
# comillas, `$'…'`, `$"…"`, `/./`, `//` y llaves. Donde bash y otro intérprete leerían
# cosas distintas salen las dos lecturas: sobra texto, no falta.
#
# Salida, una letra por línea:
#   T<texto>    el comando decodificado, con las llaves expandidas en su sitio
#   G<palabra>  un comodín que puede dar un nombre protegido
#   X<palabra>  lo mismo, en una palabra que salió de expandir llaves
# exit 3: pasó el presupuesto y la salida no está completa.
#
# prosa=1: el texto citado ya viene marcado con \037 en lugar de espacios.
# Sólo awk POSIX: corre con mawk, gawk y el de BSD.

function gasta(n) { pasos += n; if (pasos > MAX_PASOS) exit 3 }
function ocupa(n) { bytes += n; if (bytes > MAX_BYTES) exit 3 }

# ── Comodines citados ────────────────────────────────────────────────────────
# Uno citado, escapado, en un comentario o en un heredoc no lo expande el shell que
# corre el comando: `*`, `?` y `[` se cambian por \035, \034 y \033. Uno escapado fuera
# de comillas (`--include=\*.env`) lo escribe quien quiere que lo lea el programa: queda en
# \003, \002 o \001 hasta que comodines() ve si la palabra lleva `.env` escrito.
function marca(t) { gsub(/\*/, "\035", t); gsub(/\?/, "\034", t); gsub(/\[/, "\033", t); return t }
function marca_escape(c) { return c == "*" ? "\003" : (c == "?" ? "\002" : (c == "[" ? "\001" : c)) }
# Con activo=1 vuelven a ser comodines; si no, quedan como citados.
function resuelve_escape(t, activo) {
  gsub(/\003/, activo ? "*" : "\035", t); gsub(/\002/, activo ? "?" : "\034", t); gsub(/\001/, activo ? "[" : "\033", t)
  return t
}
# ¿Lleva `.env` escrito? Dentro de una clase `[…]` son letras sueltas, no el nombre.
function escrito(t) {
  if (!index(t, "env")) return 0
  t = sin_marca(t); gsub(/[\\"\047]/, "", t); gsub(/\[[^]]*\]/, "%", t)
  return index(t, ".env") > 0
}
# Nadie expande un patrón de `[[ ]]` o de `case`: sus comodines quedan en `^`, salvo los
# de una palabra con `.env` escrito, que busca esos archivos. Con `^` delante, `.key` no
# es un archivo (ANTES_KEY en el hook). El largo no cambia.
function neutro(t,   out, pal) {
  out = ""
  while (match(t, /^[ \t\n=:,<>();&|`]+|^[^ \t\n=:,<>();&|`]+/)) {
    pal = substr(t, 1, RLENGTH); t = substr(t, RLENGTH + 1)
    if (!escrito(pal)) { pal = marca(pal); gsub(/[\001-\003\033-\035]/, "^", pal) }
    out = out pal
  }
  return out
}
function sin_marca(t) {
  if (t !~ /[\001-\003\033-\035]/) return t
  gsub(/[\003\035]/, "*", t); gsub(/[\002\034]/, "?", t); gsub(/[\001\033]/, "[", t); return t
}

# Posición de la línea que cierra un heredoc cuyo cuerpo empieza en p; 0 si no está.
function cierre(s, p, delim,   largo, linea) {
  while (p <= length(s)) {
    largo = index(substr(s, p), "\n")
    linea = largo ? substr(s, p, largo - 1) : substr(s, p)
    gasta(1)
    sub(/^\t+/, "", linea)
    if (linea == delim) return p
    if (!largo) return 0
    p += largo
  }
  return 0
}

# ¿Empieza un comando en la posición i de s?
function empieza_comando(s, i,   t) {
  t = i > 24 ? "." substr(s, i - 24, 24) : substr(s, 1, i - 1)
  gsub(/\\\n/, " ", t)
  return t !~ /\\.[ \t]*$/ && t ~ /(^|[;&|(){!\n]|(^|[ \t\n;&|()])(if|elif|else|then|while|until|do|time)[ \t])[ \t]*$/
}
# Largo del interior de un `[[ … ]]`, con t desde detrás de `[[`; 0 si no se ve dónde
# cierra o si dentro puede haber un comando.
function condicion(t) {
  if (!match(t, /[ \t)(|&<>]\]\]/)) return 0
  t = substr(t, 1, RSTART)
  return t ~ /[;\n`]|[$<>]\(/ ? 0 : length(t)
}
# Largo del patrón de una rama de `case` cuyo `)` está en la posición i de s; 0 si no es
# una. El patrón son palabras separadas por `|`, tras `case … in` o `;;`: una palabra
# sola no lee ningún archivo.
function rama(s, i,   t, pal, pat) {
  t = i > 256 ? substr(s, i - 256, 256) : substr(s, 1, i - 1)
  pal = "(\"[^\"]*\"|\047[^\047]*\047|[^ \t\n;&|<>(){}\047\"`])+"
  pat = "\\(?[ \t]*" pal "([ \t]*\\|[ \t]*" pal ")*[ \t]*$"
  if (!match(t, "(;;&?|;&)[ \t\n]*" pat)) {
    # La palabra de `case` puede ser `${x%/*}`: lleva llaves.
    if (!match(t, "case[ \t]+(\"[^\"]*\"|\047[^\047]*\047|[^ \t\n;&|<>()\047\"`])+[ \t\n]+in[ \t\n]+" pat)) return 0
    if (!empieza_comando(s, i - length(t) + RSTART - 1)) return 0
  }
  match(t, pat)
  return RLENGTH
}

# Une también las líneas que terminan en `\`, salvo la de un comentario: bash no la une.
# suelto es donde sigue un carácter escapado, y dol cuántas `${` hay abiertas: en ninguno
# de los dos un `#` abre un comentario.
function marcar(s,   out, q, i, n, c, resto, delim, nd, k, p, largo, suelto, dol, hecho, v, ini, j, casos) {
  out = ""; q = ""; i = 1; n = length(s); nd = 0; suelto = 0; dol = 0; hecho = ""; ini = 0
  casos = index(s, "case") > 0
  while (i <= n) {
    # Por ventanas: en el awk de BSD cada substr() y cada unión recorren todo su texto. v
    # es el tramo de s que empieza en ini, un carácter antes de i, y hecho lo ya leído.
    if (!ini || i > ini + 700) { ini = i > 1 ? i - 1 : 1; v = substr(s, ini, 1280); hecho = hecho out; out = "" }
    j = i - ini + 1
    resto = substr(v, j, 256); gasta(1)
    if (!match(resto, q == "" ? "[\\\\'\"#<\n{}[)]" : "[\\\\'\"]")) { out = out (q == "" ? resto : marca(resto)); i += 256; continue }
    c = substr(resto, 1, RSTART - 1); out = out (q == "" ? c : marca(c)); i += RSTART - 1; j += RSTART - 1
    c = substr(v, j, 1)
    if (c == "\\" && q != "'") { resto = substr(v, j + 1, 1); out = out c (q == "" ? marca_escape(resto) : marca(resto)); i += 2; suelto = i; continue }
    if (q != "") {
      if (c == (q == "$" ? "'" : q)) q = ""
      out = out c; i++; continue
    }
    if (c == "'" || c == "\"") { q = (c == "'" && substr(v, j - 1, 1) == "$") ? "$" : c; out = out c; i++; continue }
    if (c == "{" || c == "}") {
      if (c == "{" && substr(v, j - 1, 1) == "$") dol++
      else if (c == "}" && dol) dol--
      out = out c; i++; continue
    }
    # Sólo el patrón de `[[ ]]` o de `case`: lo que sigue sí se expande a archivos.
    if (c == "[" && substr(v, j, 3) ~ /^\[\[[ \t]/ && empieza_comando(s, i) && (largo = condicion(substr(s, i + 2, 1024)))) {
      s = substr(s, 1, i + 1) neutro(substr(s, i + 2, largo)) substr(s, i + 2 + largo); ini = 0
    }
    if (c == ")" && casos && (largo = rama(s, i))) {
      if (length(out) < largo) { out = hecho out; hecho = "" }
      k = length(out) - largo; out = substr(out, 1, k) neutro(substr(out, k + 1))
    }
    if (c == "#" && i != suelto && !dol && (i == 1 || substr(v, j - 1, 1) ~ /[ \t\n;|&(]/)) {
      largo = index(substr(s, i), "\n"); if (!largo) largo = n - i + 2
      c = substr(s, i, largo - 1); sub(/\\+$/, "", c)
      out = out marca(c); i += largo - 1; continue
    }
    if (c == "<" && match(substr(v, j, 256), /^<<<|^<<-?[ \t]*(\\[^\n]|'[^'\n]*'|"[^"\n]*"|[^ \t\n;&|<>()'"\\])+/)) {
      delim = substr(v, j, RLENGTH); out = out delim; i += RLENGTH
      if (delim != "<<<") { gsub(/^<<-?[ \t]*|[\\'"]/, "", delim); delims[++nd] = delim }
      continue
    }
    out = out c; i++
    if (c == "\n") {
      for (k = 1; k <= nd; k++) if ((p = cierre(s, i, delims[k]))) { out = out marca(substr(s, i, p - i)); i = p }
      nd = 0
    }
  }
  out = hecho out
  # Una comilla sin cerrar dice que esta lectura se desfasó de la de bash: sin marcas, y
  # con las líneas unidas y sin unir.
  if (q != "") { DESFASE = 1; out = s; if (!gsub(/\\\n/, "", out)) return s; return out "\n" s }
  gsub(/\\\n/, "", out)
  return out
}

# ── Escapes numéricos ────────────────────────────────────────────────────────
# Lee hasta max dígitos de t en esa base; deja LARGO y VALOR.
function digitos(t, max, base,   d) {
  LARGO = 0; VALOR = 0
  while (LARGO < max && (d = index("0123456789abcdef", tolower(substr(t, LARGO + 1, 1)))) && substr(t, LARGO + 1, 1) != "" && d <= base) {
    VALOR = VALOR * base + d - 1; LARGO++
  }
}
# Con cualquier número de barras delante: un `eval` o un `bash -c` se come una.
# Un carácter de control termina el nombre (NUL) o separa palabras: sale un espacio.
# Por tramos que terminan en un espacio, que ningún escape cruza: en el awk de BSD cada
# substr() recorre todo su texto.
function escapes(s,   out, corte) {
  out = ""
  while (length(s) > 1000 && match(substr(s, 1, 1000), / [^ ]*$/)) {
    # escapes_de() cambia RSTART.
    corte = RSTART; out = out escapes_de(substr(s, 1, corte)); s = substr(s, corte + 1)
  }
  return out escapes_de(s)
}
function escapes_de(s,   out, barras, d, usa) {
  out = ""
  while (match(s, /\\+/)) {
    gasta(1)
    out = out substr(s, 1, RSTART - 1); barras = substr(s, RSTART, RLENGTH); s = substr(s, RSTART + RLENGTH)
    d = substr(s, 1, 1); usa = 1
    if (d == "x") digitos(substr(s, 2, 2), 2, 16)
    else if (d == "u") digitos(substr(s, 2, 4), 4, 16)
    else if (d == "U") digitos(substr(s, 2, 8), 8, 16)
    else {
      usa = 0; digitos(substr(s, 1, 3), 3, 8)
      # `\0056` de echo -e y printf %b: el cero no cuenta entre los tres dígitos.
      if (d == "0" && VALOR < 32 && substr(s, 4, 1) ~ /[0-7]/) digitos(substr(s, 1, 4), 4, 8)
      VALOR %= 256
    }
    if (!LARGO) { out = out barras; continue }
    out = out (VALOR < 33 || VALOR == 127 ? " " : (VALOR < 127 ? sprintf("%c", VALOR) : "%"))
    s = substr(s, usa + LARGO + 1)
  }
  return out s
}

# ── Llaves ───────────────────────────────────────────────────────────────────
# Lo citado, escapado o sustituido dentro de unas llaves no las parte ni las cierra:
# `.e{n,' '}v`, `.e{n,'}'}v`, `.e{n,$(echo x y)}v`. Lee la palabra de la llave con que
# empieza s siguiendo comillas desde ahí y cambia eso por `%`. Con anidada=1, `\"` abre
# comillas: es lo que ve el shell de dentro en `bash -c "…"`.
# Mira primero un tramo corto: en el awk de BSD cada substr() recorre todo su texto.
function palabra_citada(s, anidada,   w) {
  w = leer_palabra(substr(s, 1, 256), anidada)
  return (AGOTADO && length(s) > 256) ? leer_palabra(s, anidada) : w
}
function leer_palabra(s, anidada,   i, out, q, c, d, prof, par, dol, tic, cambia, n, dentro) {
  out = ""; q = ""; prof = par = dol = tic = cambia = 0; n = length(s)
  for (i = 1; i <= n; i++) {
    gasta(1)
    c = substr(s, i, 1)
    if (c == "\\") {
      while (substr(s, i + 1, 1) == "\\") i++
      d = substr(s, i + 1, 1)
      if (d == "'" || d == "\"") { if (anidada) continue; cambia = 1 }
      else if (d !~ /[ \t\n{},]/) continue
      else { out = out "%"; cambia = 1 }
      i++; continue
    }
    if (c == "'" || c == "\"") {
      if (q == "") q = c
      else if (q == c) q = ""
      continue
    }
    dentro = (q != "" || par || dol || tic)
    if (q != "'") {
      if (c == "`") { tic = !tic; out = out "%"; continue }
      if (c == "$" && substr(s, i + 1, 1) == "(") { par++; i++; out = out "%"; continue }
      if (c == "$" && substr(s, i + 1, 1) == "{") { dol++; i++; out = out "%"; continue }
      if (par && c == "(") { par++; continue }
      if (par && c == ")") { par--; continue }
      if (dol && c == "}") { dol--; continue }
    }
    if (c ~ /[ \t\n]/ && (!dentro || !prof)) break
    if (!dentro && c ~ /[;&|<>()]/) break
    if (dentro && c ~ /[ \t\n{},]/) { out = out "%"; cambia = 1; continue }
    if (c == "{") prof++
    else if (c == "}") prof--
    out = out c
  }
  SIGUE = prof > 0 ? 0 : i; AGOTADO = i > n
  return cambia ? out : ""
}
# Las palabras con algo citado dentro de sus llaves, una por línea.
function llaves_citadas(s,   out, k, w, v, pre, fin) {
  out = ""; pre = ""
  while ((k = index(s, "{"))) {
    gasta(1)
    pre = pre substr(s, 1, k - 1); s = substr(s, k)
    match(pre, /[^ \t\n]*$/); pre = substr(pre, RSTART)
    w = palabra_citada(s, 0); fin = SIGUE
    v = palabra_citada(s, 1)
    ocupa(length(pre w v))
    if (w != "") out = out "\n" pre w
    if (v != "" && v != w) out = out "\n" pre v
    k = fin > 1 ? fin - 1 : 1
    pre = pre substr(s, 1, k); s = substr(s, k + 1)
  }
  return out
}

# Alternativas de un rango `a..z`, `1..9` o `1..9..2`, en alt[]; devuelve cuántas.
function rango(r,   p, n, a, b, paso, k) {
  if (r !~ /^([A-Za-z]\.\.[A-Za-z]|-?[0-9]+\.\.-?[0-9]+)(\.\.-?[0-9]+)?$/) return 0
  n = split(r, p, /\.\./)
  paso = n == 3 ? p[3] + 0 : 1; if (paso < 0) paso = -paso; if (!paso) paso = 1
  if (r ~ /^[A-Za-z]/) { a = index(ABC, p[1]); b = index(ABC, p[2]); paso = 1 }
  else { a = p[1] + 0; b = p[2] + 0 }
  if (a > b) { k = a; a = b; b = k }
  if ((b - a) / paso > MAX_COMBINACIONES) exit 3
  n = 0
  for (k = a; k <= b; k += paso) alt[++n] = (r ~ /^[A-Za-z]/) ? substr(ABC, k, 1) : k
  return n
}
function encolar(w) {
  if (w in visto) return
  visto[w] = 1
  if (++combinaciones > MAX_COMBINACIONES) exit 3
  ocupa(length(w))
  cola[++fin_cola] = w
}
# Un paso sobre una palabra: la parte, o expande su primera llave, y encola lo que
# sale. Devuelve 0 si no hay nada que expandir.
# Ningún nombre protegido lleva `, = : ( < >`: fuera de las llaves parten la palabra, y
# así una lista de objetos de JSON cuesta la suma de sus llaves y no su producto.
function un_paso(w,   nt, i, k, m, c, prof, ult, n, pre, suf, pila, np, hallado) {
  nt = 0; i = 1; np = 0
  while (match(substr(w, i), /[{},=:(<>]/)) {
    i += RSTART - 1; gasta(1)
    c = substr(w, i, 1); tipo[++nt] = c; pos[nt] = i; par_de[nt] = 0; i++
    if (c == "{") abierta[++np] = nt
    else if (c == "}" && np) { par_de[nt] = abierta[np]; par_de[abierta[np]] = nt; np-- }
  }
  prof = 0; ult = 1; hallado = 0
  for (k = 1; k <= nt; k++) {
    if (tipo[k] == "{" && par_de[k]) prof++
    else if (tipo[k] == "}" && par_de[k]) prof--
    else if (!prof && tipo[k] !~ /[{}]/) { encolar(substr(w, ult, pos[k] - ult)); ult = pos[k] + 1; hallado = 1 }
  }
  if (hallado) { encolar(substr(w, ult)); return 1 }
  for (k = 1; k <= nt; k++) {
    if (tipo[k] != "{" || !par_de[k] || (pos[k] > 1 && substr(w, pos[k] - 1, 1) == "$")) continue
    prof = 0; n = 0; ult = pos[k] + 1
    for (m = k + 1; m < par_de[k]; m++) {
      gasta(1)
      if (tipo[m] == "{" && par_de[m]) prof++
      else if (tipo[m] == "}" && par_de[m]) prof--
      else if (tipo[m] == "," && !prof) { alt[++n] = substr(w, ult, pos[m] - ult); ult = pos[m] + 1 }
    }
    if (n) alt[++n] = substr(w, ult, pos[par_de[k]] - ult)
    else n = rango(substr(w, ult, pos[par_de[k]] - ult))
    if (!n) continue
    pre = substr(w, 1, pos[k] - 1); suf = substr(w, pos[par_de[k]] + 1)
    for (m = 1; m <= n; m++) encolar(pre alt[m] suf)
    expandida = 1
    return 1
  }
  return 0
}
function juntar_barras(w) { gsub(/\/(\.?\/)+/, "/", w); return w }
# La palabra con sus llaves expandidas, separadas por espacios.
function expandir(w,   out, k) {
  out = ""; expandida = 0; fin_cola = 0; encolar(w)
  for (k = 1; k <= fin_cola; k++)
    if (!un_paso(cola[k])) out = out " " juntar_barras(cola[k])
  return expandida ? substr(out, 2) : w
}

# ── Comodines que pueden dar un nombre protegido ─────────────────────────────
# ¿Acepta la clase `[…]` (sin corchetes) al carácter c? \005 es una clase POSIX.
function en_clase(cl, c,   neg, i, a, si) {
  neg = cl ~ /^[!^]/; if (neg) cl = substr(cl, 2)
  si = index(cl, "\005") > 0
  for (i = 1; i <= length(cl) && !si; i++) {
    a = substr(cl, i, 1)
    if (substr(cl, i + 1, 1) == "-" && i + 2 <= length(cl)) { si = (c >= a && c <= substr(cl, i + 2, 1)); i += 2 }
    else si = (c == a)
  }
  return neg ? !si || index(cl, "\005") > 0 : si
}
# ¿Puede el comodín g dar el nombre obj? Con abierto=1, obj es sólo el comienzo del
# nombre. Si obj empieza con punto, quien llama ya miró oculto(g). En `.env.` también se
# escribe el segundo punto, para que `.*rc` no cuente. Deja en LITERALES cuántos
# caracteres de g no son comodín.
function casa(g, obj, abierto,   n, i, j, largo, c, cl, clase, hay, punto, ok) {
  largo = length(obj); n = length(g); LITERALES = 0; hay = 1
  # Casi siempre basta el primer carácter: miles de comodines caben en el tope.
  c = substr(g, 1, 1)
  if (c != substr(obj, 1, 1) && c != "*" && c != "?" && c != "[") return 0
  # Y si no, cada trozo escrito entre comodines tiene que estar en el nombre.
  if (!abierto && !index(g, "[")) {
    if (g != partido) { partido = g; n_tramos = split(g, tramos, /[*?]+/) }
    for (i = 1; i <= n_tramos; i++) if (tramos[i] != "" && !index(obj, tramos[i])) return 0
  }
  for (j = 0; j <= largo; j++) est[j] = (j == 0)
  for (i = 1; i <= n && hay; i++) {
    c = substr(g, i, 1); clase = 0; gasta(1)
    if (c == "[" && match(substr(g, i + 1), /^[!^]?[^\/][^]\/]*\]/)) {
      cl = substr(g, i + 1, RLENGTH - 1); i += RLENGTH; clase = 1
    } else if (c != "*" && c != "?") LITERALES++
    hay = (abierto && est[largo])
    if (c == "*") {
      for (j = 0; j < largo; j++) {
        punto = substr(obj, j + 1, 1) == "." && (j == 0 || obj == ".env.")
        if (est[j]) { hay = 1; if (!punto) est[j + 1] = 1 }
      }
      if (est[largo]) hay = 1
      continue
    }
    if (!hay) est[largo] = 0
    for (j = largo - 1; j >= 0; j--) {
      if (est[j]) {
        punto = substr(obj, j + 1, 1)
        if (clase) ok = punto == "." && (j == 0 || obj == ".env.") ? (cl !~ /^[!^]/ && index(cl, ".") > 0) : en_clase(cl, punto)
        else if (c == "?") ok = !(punto == "." && (j == 0 || obj == ".env."))
        else ok = (c == punto)
        if (ok) { est[j + 1] = 1; hay = 1 }
      }
      est[j] = 0
    }
  }
  return est[largo]
}
# ¿El tramo de ruta lleva un comodín que cuenta? Uno citado, sólo con dos o más
# caracteres literales delante: `'.*'` es una regex, `'.e*'` puede llegar a un shell.
function cuenta(tramo,   c) {
  if (!match(tramo, /[*?\[\033-\035]/)) return 0
  c = substr(tramo, RSTART, 1)
  return RSTART > 2 || (!prosa && c ~ /[*?\[]/)
}
# ¿Puede el comodín g dar un nombre que empieza con punto? Lo cubre un punto escrito al
# principio: ni `*`, aunque quede vacío (`*.*` no da ocultos), ni `?`. Con `.env` escrito
# sí vale el `*` vacío: `*.env` lo puede interpretar el programa (`--include`, `-name`) y
# no el shell. `[.]` se acepta aunque bash no lo expanda a un oculto.
function oculto(g,   c) {
  c = substr(g, 1, 1)
  return c == "." || c == "[" || (c == "*" && escrito(g))
}
# Deja en DA la ruta que da, si no basta con la que está escrita.
function puede_dar(ruta,   n, p, k, a, b) {
  n = split(ruta, comp, "/"); DA = ""
  for (p = 1; p <= n; p++) {
    a = sin_marca(comp[p])
    if (p == n && oculto(a) && cuenta(comp[p])) {
      for (k = 1; k <= n_archivos; k++) if (casa(a, archivos[k], 0)) return 1
      if (casa(a, ".env.", 1)) return 1
    }
    if (p == n - 1 && cuenta(comp[p] "/" comp[n])) {
      b = sin_marca(comp[n])
      if (oculto(a) && casa(a, ".ssh", 0) && casa(b, "id_", 1)) return 1
      if (oculto(a) && casa(a, ".aws", 0) && casa(b, "credentials", 0)) return 1
      if (casa(a, "claude-hooks", 0) && LITERALES && casa(b, "dueno.json", 0)) return 1
    }
    if (p < n && comp[p + 1] != "" && cuenta(comp[p])) {
      # Con su nombre: ahí un archivo es secreto aunque su extensión sea de código.
      if (oculto(a) && casa(a, ".gnupg", 0)) { DA = ".gnupg/" sin_marca(comp[p + 1]); return 1 }
      if (casa(a, "secrets", 0) && LITERALES) return 1
    }
  }
  return 0
}
function comodines(w, letra,   out, cl, n, k, trozo) {
  if (w !~ /[*?\[\001-\003\033-\035]/ || index(w, "\037")) return
  # `${f%.*}` recorta una variable; no es una ruta.
  gsub(/\$\{[A-Za-z0-9_@*!]+[%#\/][^{}]*\}/, "$", w)
  gsub(/[\[\001\033][:=.][^]\/]*[:=.]\]/, "\005", w)
  # Un separador dentro de una clase no parte la palabra.
  out = ""
  while (match(w, /[\[\001\033][^]\/]+\]/)) {
    gasta(1)
    cl = substr(w, RSTART, RLENGTH); gsub(/[=:,<>();&|`]/, "\006", cl)
    out = out substr(w, 1, RSTART - 1) cl; w = substr(w, RSTART + RLENGTH)
  }
  w = out w; gsub(/[=:,]/, "\007&", w)
  n = split(w, trozo, /[=:,<>();&|`]+/)
  for (k = 1; k <= n; k++) {
    if (trozo[k] ~ /[\001-\003]/) trozo[k] = resuelve_escape(trozo[k], escrito(trozo[k]))
    # Seguido de `=`, `:` o `,` queda a mitad de una palabra y no es el final de un nombre
    # (`s/.*=//`). Con `.env` escrito, citado, o si no se sabe qué está citado, cuenta:
    # `open(".en*", "r")`.
    if (sub(/\007$/, "", trozo[k]) && !DESFASE && trozo[k] !~ /[\033-\035]/ && !escrito(trozo[k])) continue
    if (puede_dar(trozo[k])) print letra (DA == "" ? sin_marca(trozo[k]) : DA)
    # Pegado a una opción corta: `-g*.env`, `-uug.env*`.
    else if (trozo[k] ~ /^-[A-Za-z]+[^A-Za-z]/ && escrito(trozo[k])) {
      sub(/^-[A-Za-z]+/, "", trozo[k])
      if (puede_dar(trozo[k])) print letra (DA == "" ? sin_marca(trozo[k]) : DA)
    }
  }
}

BEGIN {
  # Por palabras: el awk de BSD reserva el tamaño del registro más largo cada vez que usa
  # un arreglo.
  RS = " "
  ABC = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
  # Presupuesto: cabe con margen en el tope de bin/guardia.
  MAX_COMBINACIONES = 10000; MAX_BYTES = 2000000; MAX_PASOS = 400000
  n_archivos = split(".env .env.local .env.dev .env.development .env.test .env.staging .env.prod .env.production .credentials.json", archivos, " ")
}
{ s = s (NR > 1 ? " " : "") $0 }
END {
  gsub(/[\001-\003\033-\036]/, " ", s)
  if (!prosa) s = marcar(s)
  s = escapes(s)
  # `\n` y `\t` son letras fuera de `$'…'` y separan palabras dentro.
  if (s ~ /\\[abceEfnrtv]/) { t = s; gsub(/\\(c.|[abeEfnrtv])/, " ", t); s = s "\n" t }
  s = s llaves_citadas(s)
  gsub(/\$['"]/, "", s)
  gsub(/\\[ \t]/, "%", s)
  gsub(/[\\"']/, "", s)
  s = juntar_barras(s)
  n = split(s, lineas, "\n")
  for (i = 1; i <= n; i++) {
    np = split(lineas[i], palabras, /[ \t]+/); linea = "T"
    for (j = 1; j <= np; j++) {
      w = palabras[j]; expandida = 0
      if (w ~ /\{.*(,|\.\.).*\}/) w = expandir(w)
      linea = linea " " sin_marca(w)
      m = split(w, sueltas, " ")
      for (k = 1; k <= m; k++) comodines(sueltas[k], expandida ? "X" : "G")
    }
    print linea
  }
}
