class DatoIlegible(Exception):
    """Un trabajo tiene un dato que la migración no puede convertir."""

    def __init__(self, id):
        super().__init__(f"trabajo {id}: dato ilegible")
        self.id = id
