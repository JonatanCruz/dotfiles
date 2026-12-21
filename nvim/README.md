# Neovim Configuration

> Modular Neovim with lazy.nvim, LSP, and Catppuccin Mocha theme

## Quick Reference

- **Config Path**: `~/.config/nvim/`
- **Documentation**: [docs/services/nvim.md](../docs/services/nvim.md)
- **Key Features**: Lazy.nvim plugin manager, Mason LSP, Telescope, LazyGit, nvim-cmp
- **Theme**: Catppuccin Mocha with transparency

## Quick Start

```bash
# Apply config
cd ~/dotfiles && stow nvim

# Open Neovim (plugins auto-install)
nvim

# Manage plugins
# :Lazy restore - Plugins at the commits pinned in lazy-lock.json
# :Lazy update - Update plugins (rewrites lazy-lock.json: commit it via PR)
# :Mason - Install LSP servers
```

For complete documentation, see [docs/services/nvim.md](../docs/services/nvim.md)
