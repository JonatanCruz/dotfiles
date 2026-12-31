import { crearCanalPalomar } from './adaptadores/palomar.js';
import { avisarHeladas } from './nucleo/heladas.js';

export function crearTareas({ almacen, entorno }) {
  const canal = crearCanalPalomar({
    clave: entorno.PALOMAR_CLAVE,
    destinatarios: entorno.CUIDADORES.split(','),
  });
  return {
    heladas: async () => avisarHeladas({ lecturas: await almacen.ultimasLecturas(), canal }),
  };
}
