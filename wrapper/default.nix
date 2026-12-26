{ pkgs, settings, name ? "restnish", allowUnsafeSecrets ? [ ] }:
let
  configFile = import ../inputs { inherit pkgs name settings allowUnsafeSecrets; };
in
pkgs.writeShellApplication {
  inherit name;
  passthru = { inherit configFile; };
  runtimeInputs = [ pkgs.coreutils ];
  text = ''
    dir="''${XDG_CONFIG_HOME:-$HOME/.config}/restnish/wrappers/${name}"
    export RSH_CONFIG="$dir/restish.json"
    install -d -m 700 "$dir"
    # Restish rejects world-readable files, so a link into the store won't do.
    tmp=$(mktemp "$dir/.config.XXXXXX")
    trap 'rm -f "$tmp"' EXIT
    cat ${configFile} > "$tmp"
    mv -Tf "$tmp" "$RSH_CONFIG"
    exec ${pkgs.lib.getExe pkgs.restish} "$@"
  '';
}
