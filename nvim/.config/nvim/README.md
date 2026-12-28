# Neovim Configuration

> Modular Neovim with lazy.nvim, LSP, and Catppuccin Mocha theme

## Quick Reference

- **Config Path**: `~/.config/nvim/`
- **Documentation**: [docs/services/nvim.md](../../../docs/services/nvim.md)
- **Architecture**: Modular structure with utils, constants, and categorized plugins
- **Key Features**: Lazy.nvim, Mason LSP, Telescope, LazyGit, nvim-cmp
- **Theme**: Catppuccin Mocha with centralized transparency system

## Structure

```
nvim/.config/nvim/
├── init.lua                # Entry point
├── lua/
│   ├── config/             # Core configuration (options, keymaps, autocmds)
│   ├── snippets/           # LuaSnip snippets per language
│   ├── utils/              # Shared utilities (icons, colors, transparency)
│   └── plugins/            # Categorized plugins (ui/, editor/, coding/, lsp/, git/, tools/, debug/, test/)
└── docs/                   # Contribution and snippet guides
```

## Quick Start

```bash
# Apply config
cd ~/dotfiles && stow nvim

# Open Neovim (plugins auto-install)
nvim

# Manage plugins
:Lazy restore # Plugins at the commits pinned in lazy-lock.json
:Lazy update  # Update plugins (rewrites lazy-lock.json: commit it via PR)
:Mason        # Install LSP servers
```

For complete documentation, see [docs/services/nvim.md](../../../docs/services/nvim.md)
