{ lib }:
let
  inherit (builtins) toJSON;
in
rec {
  # A store path containing a Restish config file.
  mkConfigFile =
    { pkgs
    , settings ? null
    , text ? null
    , name ? "restish.json"
    }:
      if text != null && settings != null then
        throw "restnish.mkConfigFile: pass either `settings` or `text`, not both"
      else if text != null then
        pkgs.writeText name text
      else if settings != null then
        pkgs.writeText name (toJSON settings)
      else
        throw "restnish.mkConfigFile: pass either `settings` or `text`";

  # A wrapper that installs the config with mode 0600 and runs Restish with RSH_CONFIG set.
  mkWrapper =
    { pkgs
    , configFile
    , name ? "restnish"
    , restish ? pkgs.restish
    , configPath ? null
    }:
      let
        configPathCode =
          if configPath == null then
            ''cfg="''${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json"''
          else
            ''cfg=${lib.escapeShellArg (toString configPath)}'';
      in
      pkgs.writeShellApplication {
        inherit name;
        runtimeInputs = [ restish pkgs.coreutils pkgs.diffutils ];
        meta.mainProgram = name;
        text = ''
          ${configPathCode}
          src=${lib.escapeShellArg (toString configFile)}

          cfgdir="$(dirname "$cfg")"
          if [ ! -d "$cfgdir" ]; then
            install -d -m 700 "$cfgdir"
          fi

          if [ -L "$cfg" ]; then
            rm -f "$cfg"
          fi

          if [ -f "$cfg" ] && cmp -s "$src" "$cfg"; then
            chmod 600 "$cfg"
          else
            tmp="$(mktemp "$cfgdir/.restish.json.XXXXXX")"
            trap 'rm -f "$tmp"' EXIT
            install -m 600 "$src" "$tmp"
            mv -f "$tmp" "$cfg"
            trap - EXIT
          fi

          export RSH_CONFIG="$cfg"
          exec ${lib.getBin restish}/bin/restish "$@"
        '';
      };

  # Config file plus wrapper, for consumers that install the config themselves.
  mkRestish =
    { pkgs
    , settings ? null
    , text ? null
    , configName ? "restish.json"
    , name ? "restnish"
    , restish ? pkgs.restish
    , configPath ? null
    }:
      let
        configFile = mkConfigFile {
          inherit pkgs settings text;
          name = configName;
        };
        package = mkWrapper {
          inherit pkgs configFile name restish configPath;
        };
      in {
        inherit configFile package;
      };

  mkRestishPackage = args: (mkRestish args).package;
}
