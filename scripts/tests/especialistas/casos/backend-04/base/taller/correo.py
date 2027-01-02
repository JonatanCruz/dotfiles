class FallaDeCorreo(Exception):
    """El servicio no aceptó el mensaje. Los códigos están en docs/correo.md."""

    def __init__(self, codigo, esperar=None):
        super().__init__(codigo)
        self.codigo = codigo
        self.esperar = esperar
