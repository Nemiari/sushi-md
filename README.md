# sushi-md

Markdown prveiew plugin for GNOME Sushi 51+ (`plugin-api-1`) rendered using [md4c](https://github.com/mity/md4c) and WebKitGTK 6.0.

![preview.png](preview.png)

## Build & Install
```nix
inputs = {
	sushi-md.url = "github:nemiari/sushi-md";
}
```
Add `github:nemiari/sushi-md` to your flake inputs and choose one of the following:

### 1. Flake NixOS Module (recommended for non-Home Manager)
`nixosModules.default` (`nixosModules.sushi`) extends `services.gnome.sushi` with `package` and `pluginPkgs` for multiple system-level plugins.

```nix
imports = [ inputs.sushi-md.nixosModules.default ];

services.gnome.sushi = {
	enable = true;
	pluginPkgs = [
		inputs.sushi-md.packages.${pkgs.stdenv.hostPlatform.system}.sushi-md
	];
};
```

### 2. Home Manager
Load the flake's `homeManagerModules.default`, then enable the plugin with `programs.sushi-md.enable = true;`

### 3. Wrapped Sushi package
GNOME Sushi wrapped with the plugin pre-installed. This is the simplest option, but will conflict ith any other sushi plugin unless you install those manually.

`packages.${pkgs.stdenv.hostPlatform.system}.sushi-with-md`

## Manual build & install (Not recommended)
Build a fully portable plugin (requires static `md4c` and `libc`, `meson`, `ninja`, and a C compiler; on Nix, enter `nix develop .#static` first):

```sh
meson setup build --buildtype=release -Dstandalone=true
ninja -C build
```

then either manually place `build/markdown.js` and `build/sushi-md-html` into `~/.local/share/sushi/plugins-1` or just run this:
```sh
mkdir -p ~/.local/share/sushi/plugins-1
cp build/markdown.js build/sushi-md-html ~/.local/share/sushi/plugins-1/
```



## License

GPL-2.0-or-later
