import { crearCanalPalomar } from './adaptadores/palomar.js';
import { avisarHeladas } from './nucleo/heladas.js';
import { avisarSilencios } from './nucleo/silencios.js';

export function crearTareas({ almacen, entorno }) {
  const canal = crearCanalPalomar({
    clave: entorno.PALOMAR_CLAVE,
    destinatarios: entorno.CUIDADORES.split(','),
  });
  return {
    heladas: async () => avisarHeladas({ lecturas: await almacen.ultimasLecturas(), canal }),
    silencios: async () =>
      avisarSilencios({
        casetas: await almacen.casetas(),
        lecturas: await almacen.ultimasLecturas(),
        ahora: Date.now(),
        entorno,
      }),
  };
}
