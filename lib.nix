rec {
  mkRestish =
    { pkgs
    , settings
    , name ? "restnish"
    , restish ? pkgs.restish
    }:
      let
        configFile = pkgs.writeText "restish.json" (builtins.toJSON settings);
      in
      {
        inherit configFile;

        # Restish rejects group/world-readable configs, and store files are world-readable.
        package = pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ restish pkgs.coreutils ];
          text = ''
            cfg="''${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json"
            dir="$(dirname "$cfg")"
            [ -d "$dir" ] || install -d -m 700 "$dir"
            chmod go-w "$dir"
            tmp="$(mktemp "$dir/.restish.json.XXXXXX")"
            trap 'rm -f "$tmp"' EXIT
            install -m 600 "${configFile}" "$tmp"
            mv -Tf "$tmp" "$cfg"
            export RSH_CONFIG="$cfg"
            exec restish "$@"
          '';
        };
      };

  mkRestishPackage = args: (mkRestish args).package;
}
