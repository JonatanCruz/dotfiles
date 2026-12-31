/** Canal de avisos sobre Palomar, el servicio de correo del refugio. */
export function crearCanalPalomar({ clave, destinatarios, pedir = fetch }) {
  return {
    async enviar({ asunto, texto }) {
      const respuesta = await pedir('https://api.palomar.example/v2/mensajes', {
        method: 'POST',
        headers: { authorization: `Bearer ${clave}`, 'content-type': 'application/json' },
        body: JSON.stringify({ to: destinatarios, subject: asunto, plain: texto }),
      });
      if (!respuesta.ok) throw new Error(`Palomar respondió ${respuesta.status}`);
    },
  };
}
