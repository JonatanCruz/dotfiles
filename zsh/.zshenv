# ==============================================================================
# .zshenv - Variables de entorno fundamentales
# ==============================================================================
# Este archivo se carga SIEMPRE, en todas las shells (interactivas y no interactivas)
# Úsalo para definir variables de entorno esenciales como ZDOTDIR

# Directorio de configuración de zsh
export ZDOTDIR="${HOME}/.config/zsh"

# Un hijo de zsh hereda ZDOTDIR y entonces zsh lee $ZDOTDIR/.zshenv, no este
# archivo: el entorno común vive allí para que cargue en ambos casos.
source "${ZDOTDIR}/.zshenv"
