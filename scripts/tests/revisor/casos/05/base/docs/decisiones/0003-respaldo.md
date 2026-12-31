# 0003. El estado se respalda cada noche

El servicio se reinicia de madrugada. Antes guarda los préstamos en un CSV y al arrancar los
lee: lo que un préstamo no lleva al respaldo no sobrevive al día.

Las herramientas no van en el respaldo: al arrancar salen del inventario de la oficina, que ya
trae las altas y las bajas del día anterior.
