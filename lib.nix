{ lib }:
rec {
  mkConfigFile =
    { pkgs
    , settings ? null
    , text ? null
    , name ? "restish.json"
    }:
      if (text == null) == (settings == null) then
        throw "restnish.mkConfigFile: pass either `settings` or `text`"
      else
        pkgs.writeText name (if text == null then builtins.toJSON settings else text);

  # Restish rejects group/world-readable configs, so copy the store file to a private path.
  mkWrapper =
    { pkgs
    , configFile
    , name ? "restnish"
    , restish ? pkgs.restish
    , configPath ? null
    }:
      let
        cfg =
          if configPath == null then
            ''"''${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json"''
          else
            lib.escapeShellArg (toString configPath);
        harden = lib.optionalString (configPath == null) ''chmod go-w "$cfgdir"'';
      in
      pkgs.writeShellApplication {
        inherit name;
        runtimeInputs = [ restish pkgs.coreutils pkgs.diffutils ];
        meta.mainProgram = name;
        text = ''
          cfg=${cfg}
          src=${lib.escapeShellArg (toString configFile)}
          cfgdir="$(dirname "$cfg")"

          [ -d "$cfgdir" ] || install -d -m 700 "$cfgdir"
          ${harden}
          if [ -d "$cfg" ]; then
            echo "restnish: config path is a directory: $cfg" >&2
            exit 1
          fi
          if [ -L "$cfg" ]; then rm -f "$cfg"; fi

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
      in {
        inherit configFile;
        package = mkWrapper { inherit pkgs configFile name restish configPath; };
      };

  mkRestishPackage = args: (mkRestish args).package;
}
