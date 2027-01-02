# Respaldos del club de ajedrez

Los respaldos de las partidas de un club. Bash, compatible con la versión 3.2.

- `respaldar.sh <carpeta> <origen>`: hace el respaldo del día.
- `docs/decisiones/`: las decisiones del proyecto.

`restaurar <archivo> <destino>` extrae un respaldo en una carpeta vacía y comprueba sus partidas; termina con 0 si está completo. Viene instalado en las máquinas de respaldo.

Tests: `bash pruebas/correr.sh`
