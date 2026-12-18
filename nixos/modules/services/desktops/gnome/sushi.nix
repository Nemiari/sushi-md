# GNOME Sushi daemon.

{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.gnome.sushi;

  sushiPackage =
    if cfg.pluginPkgs == [ ] then
      cfg.package
    else
      cfg.package.overrideAttrs (old: {
        postInstall = (old.postInstall or "") + ''
          mkdir -p "$out/lib/sushi/plugins-1"
          for plugin in ${lib.escapeShellArgs cfg.pluginPkgs}; do
            if [ -d "$plugin/lib/sushi/plugins-1" ]; then
              dir="$plugin/lib/sushi/plugins-1"
            elif [ -d "$plugin/share/sushi/plugins-1" ]; then
              dir="$plugin/share/sushi/plugins-1"
            else
              continue
            fi
            for f in "$dir"/*; do
              [ -e "$f" ] || continue
              ln -s "$f" "$out/lib/sushi/plugins-1/"
            done
          done
        '';
      });
in
{
  meta = {
    teams = [ lib.teams.gnome ];
  };

  ###### interface

  options = {
    services.gnome.sushi = {
      enable = lib.mkEnableOption "Sushi, a quick previewer for Nautilus";

      package = lib.mkPackageOption pkgs "sushi" { };

      pluginPkgs = lib.mkOption {
        type = lib.types.listOf lib.types.package;
        default = [ ];
        example = lib.literalExpression "[ pkgs.sushi-md ]";
        description = ''
          List of Sushi plugin packages to install into Sushi's system plugin
          directory (`lib/sushi/plugins-1`). Each package is checked for files
          under `lib/sushi/plugins-1` (falling back to `share/sushi/plugins-1`).
        '';
      };
    };
  };

  ###### implementation

  config = lib.mkIf cfg.enable {
    environment.systemPackages = [ sushiPackage ];

    services.dbus.packages = [ sushiPackage ];
  };
}
