# Dotfiles

## Screenshots
### Cosmic
![Screenshot #1](images/screenshot1.png)

### i3
![Screenshot #2](images/screenshot2.png)

### Gnome
![Screenshot #3](images/screenshot3.png)

## Contents
- Distro:
    - [CachyOS](https://cachyos.org/)
    - [Endeavour OS](https://endeavouros.com/)
- Desktop Environment:
    - [Cosmic](https://system76.com/cosmic)
    - [i3](https://i3wm.org/)
    - [Gnome](https://www.gnome.org/)
        - With [Pop shell tiling plugin](https://github.com/pop-os/shell)
    - [Hyprland](https://hypr.land/)
        - With [supershell](configs/supershell) (a fork, see below)
- Terminal:
    - [Ghostty](config/ghostty)
    - [Alacritty](config/Alacritty)
- Shell:
    - [Fish](config/fish)
    - [Powershell](config/Powershell)
    - With [Oh-my-posh powerline](https://ohmyposh.dev/)
- Editor: 
    - [Neovim](https://neovim.io/):
        - [AstroNvim](https://astronvim.com/) with [config](config/AstroNvim)
        - [Custom config](config/nvim) based on [kickstart.nvim](https://github.com/nvim-lua/kickstart.nvim),
    - [Helix](https://helix-editor.com/):
    - [VsCode](https://code.visualstudio.com/)
- File browser:
    - [yazi](https://yazi-rs.github.io/)
    - (Linux) [ranger](https://github.com/ranger/ranger)
    - (Windows) [lf](https://github.com/gokcehan/lf)
- Process Monitor:
    - [Bottom](https://github.com/ClementTsang/bottom)
    - [Oxker](https://github.com/mrjackwills/oxker)
- App launcher:
    - [Rofi](https://github.com/davatorium/rofi)
- Finder:
    - [fd](https://github.com/sharkdp/fd)
    - [ripgrep](https://github.com/BurntSushi/ripgrep)
    - (Windows) [Everything](https://www.voidtools.com/downloads/)
- Themes:
    - (Gnome)[Graphite-gtk-theme](https://github.com/vinceliuice/Graphite-gtk-theme)
    - (Gnome)[Orchis-theme](https://github.com/vinceliuice/Orchis-theme)
    - (Icon) [Tela Circle Icon Theme](https://github.com/vinceliuice/Tela-circle-icon-theme)
    - (Cursor)[Oreo Cursors](https://github.com/varlesh/oreo-cursors)
    - (colorscheme)[Embark](https://github.com/embark-theme/vim)
    - (colorscheme)[Everforest](https://github.com/sainnhe/everforest)
- Journal Note taking:
    - [Blinko](https://github.com/blinkospace/blinko)
    - [LogSeq](https://logseq.com/)
    - [Obsidian](https://obsidian.md/)

## Hyprland: supershell fork

`configs/supershell` is a fork of [d1rshan/supershell](https://github.com/d1rshan/supershell) at commit
`f24b3a5` (2026-12-17), kept as plain files. `hypr/` is linked as `~/.config/hypr` and `quickshell/` as
`~/.config/quickshell`. The keybinds are listed in its [README](configs/supershell/README.md).

Changed from upstream:

- `hypr/hyprland.lua`: Alacritty as terminal and Nautilus as file manager, NVIDIA environment (the GPU is
  selected through `hypr/nvidia-drm-card`), polkit agent and clipboard history on startup, Swedish as second
  keyboard layout, exit keys and screenshot keys.
- `hypr/hypridle.conf`: no automatic lock and no automatic suspend; the screen only blanks.
- `hypr/keymap.xkb`: US and Swedish layouts switched with the Menu key, Caps Lock acts as Escape.
- `quickshell/services/Apps.qml`: Alacritty as terminal.
- `quickshell/lock/Lock.qml`, `quickshell/lock/LockFace.qml`: the lock submits on Enter instead of after
  four characters.
- `quickshell/scripts/record.sh`: a press stops every running recorder instead of only the tracked one, and a
  lock keeps two quick presses from starting two recorders.

Machine-specific, outside the fork:

- `configs/supershell-local/monitors.lua` holds the monitor layout and is reached through `hypr/monitors.lua`.
- `hypr/nvidia-drm-card` is a git-ignored symlink to the NVIDIA card. After a fresh clone, recreate it with
  `ln -s /dev/dri/by-path/pci-0000:01:00.0-card ~/.config/hypr/nvidia-drm-card`, otherwise Hyprland does not start.

To take changes from upstream, clone it next to this directory and diff it against `configs/supershell`.

