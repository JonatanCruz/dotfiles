/** Si la función lanza, o la promesa se rechaza, con un error de esa clase. */
export async function fallaCon(accion, Clase) {
  try {
    await accion();
    return false;
  } catch (error) {
    return error instanceof Clase;
  }
}
