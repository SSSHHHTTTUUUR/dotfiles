# Patched Wofi on Fedora

The Fedora installer builds Wofi 1.5.3 with the five patches from
`~/nixos/core/packages/wofi.nix`. The user-local binary is installed at
`~/.local/libexec/dotfiles/wofi`. The launcher and clipboard picker use it
when available and fall back to the distro Wofi otherwise.

To build it separately on Fedora, run these commands from the dotfiles root.

```sh
sudo dnf install gcc meson ninja-build pkgconf-pkg-config gtk3-devel wayland-devel cpio
bash system/wofi/build.sh
```

The build takes its source archive from Fedora's signed Wofi source RPM.

With the patched build, Shift+Delete removes the highlighted clipboard entry
and keeps the picker open. The picker saves those deletions when it closes,
including on Escape. Text and image rows have independent heights. The other
patches ellipsize long labels, prioritize Wofi's stylesheet, and let Right and
Left open and close launcher actions.

The patches are from the NixOS core repository and are distributed under
Wofi's GPL-3.0-only license; see [COPYING.md](COPYING.md).
