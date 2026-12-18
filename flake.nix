{
  description = "Dev flake for sushi-md";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;

      mkSushiMd =
        pkgs:
        pkgs.stdenv.mkDerivation {
          pname = "sushi-md";
          version = "0.1.0";
          src = self;

          strictDeps = true;

          nativeBuildInputs = [
            pkgs.meson
            pkgs.ninja
            pkgs.pkg-config
          ];

          buildInputs = [
            pkgs.md4c
          ];

          doCheck = true;
          nativeCheckInputs = [
            pkgs.python3
          ];

          meta = {
            description = "Markdown preview plugin for GNOME Sushi";
            license = pkgs.lib.licenses.gpl2Plus;
            platforms = pkgs.lib.platforms.linux;
            mainProgram = "sushi-md-html";
          };
        };

      mkSushiWithMd =
        pkgs: sushiMd:
        pkgs.sushi.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            mkdir -p "$out/lib/sushi/plugins-1"
            ln -s "${sushiMd}/lib/sushi/plugins-1/markdown.js" "$out/lib/sushi/plugins-1/markdown.js"
          '';
        });
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          sushi-md = mkSushiMd pkgs;
        in
        {
          inherit sushi-md;
          sushi-with-md = mkSushiWithMd pkgs sushi-md;
          default = sushi-md;
        }
      );

      overlays.default = final: _prev: {
        sushi-md = mkSushiMd final;
        sushi-with-md = mkSushiWithMd final final.sushi-md;
      };

      nixosModules = {
        sushi = {
          disabledModules = [ "services/desktops/gnome/sushi.nix" ];
          imports = [ ./nixos/modules/services/desktops/gnome/sushi.nix ];
        };
        default = self.nixosModules.sushi;
      };

      homeManagerModules.default =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        let
          cfg = config.programs.sushi-md;
        in
        {
          options.programs.sushi-md = {
            enable = lib.mkEnableOption "GNOME Sushi Markdown preview plugin (md4c)";
            package = lib.mkOption {
              type = lib.types.package;
              default = self.packages.${pkgs.stdenv.hostPlatform.system}.sushi-md;
              description = "The sushi-md package to install.";
            };
          };

          config = lib.mkIf cfg.enable {
            xdg.dataFile."sushi/plugins-1/markdown.js".source =
              "${cfg.package}/share/sushi/plugins-1/markdown.js";
          };
        };

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            inputsFrom = [ self.packages.${system}.sushi-md ];
            packages = [
              pkgs.python3
              pkgs.sushi
              pkgs.gjs
            ];
          };
          static = (pkgs.mkShell.override { stdenv = pkgs.pkgsStatic.stdenv; }) {
            nativeBuildInputs = [
              pkgs.meson
              pkgs.ninja
              pkgs.pkg-config
              pkgs.python3
            ];
            buildInputs = [
              pkgs.pkgsStatic.md4c
            ];
          };
        }
      );

      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          sushi-md = self.packages.${system}.sushi-md;
        in
        {
          inherit sushi-md;
        }
      );
    };
}
