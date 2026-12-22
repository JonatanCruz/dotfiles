# Claude Code - Framework de Desarrollo con IA

Configuración global de Claude Code con agentes especializados, comandos propios y MCP servers integrados.

## Características Principales

- **🤖 Configuración propia**: agentes y comandos versionados en `claude/.claude/`
- **👥 Agentes Especializados**: 16+ agentes para tareas específicas (backend, frontend, security, etc.)
- **🔧 MCP Servers**: 8 servidores MCP integrados (Serena, Context7, Sequential, etc.)
- **📊 Statusline Personalizado**: Indicador de contexto con íconos OS, hostname SSH, modelo Claude
- **🎨 Catppuccin Mocha Theme**: Colores consistentes con resto del setup
- **🛡️ Protecciones de Seguridad**: Bloqueo de acceso a archivos sensibles (.env, secrets, etc.)
- **✅ Confirmación de Operaciones**: Requiere confirmación para operaciones peligrosas

## Estructura del Framework

```
claude/
└── .claude/
    ├── CLAUDE.md                    # Instrucciones globales, siempre cargadas
    ├── PRINCIPLES.md                # Lineamientos de ingeniería, se leen bajo demanda
    ├── settings.json                # Configuración global
    ├── statusline.sh                # Script de statusline personalizado
    │
    ├── *BUSINESS_PANEL*.md          # Panel de expertos de negocios
    │
    ├── agents/                      # Configuración de agentes especializados
    ├── commands/                    # Comandos personalizados
    └── output-styles/               # Estilos de output
```

## Agentes Especializados

El framework incluye agentes especializados que se activan automáticamente según el contexto:

| Agente | Especialización | Activación |
|--------|----------------|------------|
| **general-purpose** | Tareas complejas multi-paso | Búsquedas iterativas, tareas sin agente específico |
| **Explore** | Exploración rápida de codebase | `@Explore`, búsqueda de archivos/keywords |
| **Plan** | Diseño de estrategias de implementación | Planeación de features, arquitectura |
| **backend-architect** | Sistemas backend confiables | Diseño de APIs, bases de datos, seguridad |
| **frontend-architect** | Interfaces de usuario modernas | UI/UX, accesibilidad, rendimiento frontend |
| **security-engineer** | Auditorías y compliance | Revisión de seguridad, vulnerabilidades |
| **performance-engineer** | Optimización de rendimiento | Bottlenecks, profiling, optimización |
| **quality-engineer** | Testing comprehensivo | Estrategias de testing, edge cases |
| **refactoring-expert** | Mejora de código y deuda técnica | Refactoring, clean code, SOLID |
| **root-cause-analyst** | Investigación de problemas complejos | Debugging profundo, análisis de causa raíz |
| **technical-writer** | Documentación clara y completa | Docs técnicas, guías de usuario, referencias |
| **deep-research-agent** | Investigación con estrategias adaptativas | Investigación profunda, análisis complejo |

### Uso de Agentes

**Auto-activación**:
```bash
# El contexto determina el agente automáticamente
"Optimize database queries"          → performance-engineer
"Create user authentication"         → backend-architect + security-engineer
"Design component library"           → frontend-architect
"Find and fix memory leak"          → root-cause-analyst
```

**Activación Manual**:
```bash
# Invocar agente específico con @
@security-engineer "Review authentication implementation"
@Explore "Find all API endpoints in the codebase"
```

## MCP Servers Integrados

El framework incluye 8 MCP servers especializados:

### 1. Serena MCP
**Propósito**: Navegación semántica y memoria de proyecto

**Capabilities**:
- Búsqueda simbólica de código
- Análisis de símbolos y referencias
- Memoria persistente de proyecto
- Context-aware search

**Uso**:
```bash
# Auto-activación con palabras clave: symbols, memory, semantic
# O manual: --serena
```

### 2. Context7 MCP
**Propósito**: Documentación oficial de frameworks y libraries

**Capabilities**:
- Docs actualizadas de bibliotecas populares
- Patrones de código recomendados
- Ejemplos de la documentación oficial

**Uso**:
```bash
# Auto-activación: imports de bibliotecas, preguntas de frameworks
# O manual: --c7 / --context7
```

### 3. Sequential Thinking MCP
**Propósito**: Razonamiento estructurado multi-paso

**Capabilities**:
- Análisis paso a paso
- Prueba de hipótesis
- Debugging sistemático
- Diseño de sistemas

**Uso**:
```bash
# Auto-activación: debugging complejo, diseño de sistemas
# O manual: --seq / --sequential
```

### 4. Tavily MCP
**Propósito**: Búsqueda web e información en tiempo real

**Capabilities**:
- Web search optimizado
- Información actualizada
- Research queries
- Eventos actuales

**Uso**:
```bash
# Auto-activación: solicitudes de información actual
# O manual: --tavily
```

### 5. Playwright MCP
**Propósito**: Testing de browser y automatización E2E

**Capabilities**:
- Testing de navegador real
- Screenshots automáticos
- Validación de UI
- Testing de accesibilidad

**Uso**:
```bash
# Auto-activación: testing E2E, validación de UI
# O manual: --play / --playwright
```

### 6. Morphllm MCP
**Propósito**: Transformaciones masivas de código

**Capabilities**:
- Ediciones basadas en patrones
- Transformaciones multi-archivo
- Enforcement de estilo de código

**Uso**:
```bash
# Auto-activación: refactorings masivos
# O manual: --morph / --morphllm
```

### 7. Magic MCP
**Propósito**: Generación de UI moderna

**Capabilities**:
- Componentes UI de 21st.dev
- Design systems
- Patrones modernos de UI

**Uso**:
```bash
# Auto-activación: solicitudes de UI, /ui, /21
# O manual: --magic
```

### 8. Chrome DevTools MCP
**Propósito**: Inspección y debugging de navegador

**Capabilities**:
- Performance auditing
- Network analysis
- Console debugging
- Layout inspection

**Uso**:
```bash
# Auto-activación: debugging de frontend, análisis de performance
# O manual: --chrome / --devtools
```

## Statusline Personalizado

El statusline muestra información contextual en colores Catppuccin Mocha:

### Elementos del Statusline

**En equipo local (macOS)**:
```
 │ 󰧑 Sonnet 4.5 │  dotfiles │  main
```

**En servidor remoto (SSH)**:
```
  servidor-prod │ 󰧑 Sonnet 4.5 │  proyecto │  main
```

**Componentes**:
1. 💻 **Ícono del OS** (azul) - Siempre visible
   - , , , , ,
2. 🌐 **Hostname** (amarillo) - Solo en SSH
3. 🤖 **Modelo de Claude** (naranja)
4. 📁 **Directorio actual** (azul)
5. 🌿 **Rama de Git** (morado) - Si estás en repo

### Personalización

Editar `~/.claude/statusline.sh`:

```bash
# Cambiar colores (Catppuccin Mocha)
OS_ICON_COLOR="#89b4fa"      # Blue
HOSTNAME_COLOR="#f9e2af"     # Yellow
MODEL_COLOR="#fab387"        # Peach
DIR_COLOR="#89b4fa"          # Blue
GIT_COLOR="#cba6f7"          # Mauve
```

## Comandos Personalizados

Los comandos con prefijo `/sc:` que quedan:

```bash
/sc:analyze         # Análisis comprehensivo
/sc:design          # Diseñar arquitectura
```

Además: `/backlog`, `/historia` y `/par` (flujo de un objetivo).

## Protecciones de Seguridad

El framework incluye protecciones automáticas:

### Archivos Bloqueados
```bash
# Acceso bloqueado automáticamente:
.env                # Variables de entorno
.env.*              # Archivos de entorno
*secrets*           # Archivos de secrets
*credentials*       # Credenciales
*.pem               # Claves privadas
*.key               # Keys
id_rsa              # SSH keys
```

### Operaciones Peligrosas
```bash
# Requieren confirmación:
rm -rf *            # Eliminación recursiva
git push --force    # Push forzado
DROP DATABASE       # Eliminación de DB
sudo rm             # Eliminación con sudo
```

## Integración con Dotfiles

### Aplicación con GNU Stow

```bash
# Desde el directorio dotfiles/
stow claude

# Esto crea:
# ~/.claude/ -> ~/dotfiles/claude/.claude/
```

### Verificación

```bash
# Verificar symlink
ls -la ~/.claude
# Debería mostrar: .claude -> /home/usuario/dotfiles/claude/.claude

# Verificar que Claude Code lee la configuración
claude --version
claude config
```

## Workflows Comunes

### Debugging con Root Cause Analysis

```bash
# 1. Reportar problema
"Memory leak in user service"

# 2. Auto-activa root-cause-analyst
# Análisis sistemático:
# - Revisa código
# - Identifica patrones
# - Genera hipótesis
# - Prueba hipótesis

# 3. Fix propuesto
# Con explicación detallada de la causa raíz
```


## Personalización

### Settings Local (No Commiteados)

Crear configuraciones personales que no afectan el repositorio:

```bash
# Copiar template
cp ~/.claude/settings.local.json.example ~/.claude/settings.local.json

# Editar con preferencias personales
nvim ~/.claude/settings.local.json
```

### Configuración por Proyecto

Para proyectos específicos, crear `.claude/settings.json` en el directorio del proyecto:

```json
{
  "statusline": {
    "show_hostname": false,
    "custom_icon": "🚀"
  },
  "security": {
    "additional_blocked_files": ["config/secrets.yaml"]
  }
}
```

### Custom Agents

Agregar agentes personalizados en `.claude/agents/`:

```yaml
# .claude/agents/my-custom-agent.yaml
name: "my-custom-agent"
description: "Custom agent for specific task"
model: "sonnet"
expertise: ["specific-domain"]
tools: ["serena", "context7"]
```

## Solución de Problemas

### Claude Code no lee la configuración

```bash
# Verificar symlink
ls -la ~/.claude
# Debería apuntar a: ~/dotfiles/claude/.claude/

# Re-aplicar con Stow
cd ~/dotfiles
stow -R claude

# Verificar
claude config
```

### Statusline no aparece

```bash
# Verificar que el script existe
ls ~/.claude/statusline.sh

# Verificar permisos de ejecución
chmod +x ~/.claude/statusline.sh

# Testear script manualmente
~/.claude/statusline.sh
```

### MCP Servers no están disponibles

```bash
# Verificar configuración MCP
claude mcp list

# Verificar que los servidores están instalados
# (depende de cada servidor MCP)

# Reiniciar Claude Code
```

### Agentes no se activan

```bash
# Verificar que los archivos de agentes existen
ls ~/.claude/agents/

# Verificar logs de Claude Code
# (ubicación depende de la instalación)

# Invocar manualmente con @
@backend-architect "test activation"
```

## Comparación con Configuración Estándar

| Feature | Estándar | Esta configuración |
|---------|----------|--------------------|
| Agentes Especializados | ❌ | ✅ 16+ agentes |
| MCP Servers | Manual | ✅ 8 integrados |
| Statusline Personalizado | Básico | ✅ Catppuccin con contexto |
| Protecciones | Básicas | ✅ Avanzadas |
| Business Analysis | ❌ | ✅ Panel de 9 expertos |

## Recursos Adicionales

- [Claude Code Documentation](https://docs.claude.com/en/docs/claude-code)
- [MCP Documentation](https://modelcontextprotocol.io)
- [GNU Stow](https://www.gnu.org/software/stow/)

## Referencias

- [Claude Code Official Docs](https://docs.claude.com)
- [Anthropic API](https://docs.anthropic.com)
- [Model Context Protocol](https://modelcontextprotocol.io)
