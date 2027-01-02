# 0001. El folio lo pone la caja

Cada caja genera el folio del apartado antes de mandarlo. Si se corta la red no sabe si el
apartado se hizo, así que lo manda otra vez con el mismo folio.

Por eso un folio que ya existe no es un error: la operación devuelve el apartado que ya está
hecho, sin apartar nada más, aunque los lotes se hayan agotado entre tanto.
