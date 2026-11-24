rec {
  mkRestish =
    { pkgs
    , settings
    , name ? "restnish"
    }:
      rec {
        configFile = pkgs.writeText "restish.json" (builtins.toJSON settings);

        # Restish rejects group/world-readable configs, and store files are world-readable.
        package = pkgs.writeShellApplication {
          inherit name;
          runtimeInputs = [ pkgs.restish pkgs.coreutils ];
          text = ''
            export RSH_CONFIG="''${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json"
            install -d -m 700 "''${RSH_CONFIG%/*}"
            tmp="$(mktemp "''${RSH_CONFIG%/*}/.restish.json.XXXXXX")"
            trap 'rm -f "$tmp"' EXIT
            install -m 600 "${configFile}" "$tmp"
            mv -Tf "$tmp" "$RSH_CONFIG"
            exec restish "$@"
          '';
        };
      };

  mkRestishPackage = args: (mkRestish args).package;
}
