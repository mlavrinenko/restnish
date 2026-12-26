{ pkgs, github, figma }:
let
  inherit (pkgs.lib) getExe optionalString;
in
{
  secrets = import ./secrets.nix { inherit pkgs; };

  client = pkgs.runCommand "test-client" { nativeBuildInputs = [ pkgs.go ]; } ''
    cp ${getExe github} repo-info
    ${optionalString pkgs.stdenv.hostPlatform.isLinux ''
      ${getExe pkgs.file} repo-info | grep 'statically linked'
    ''}
    export CLIENT="$PWD/repo-info" HOME="$TMPDIR" CGO_ENABLED=0
    go test -v -timeout 45s ${./client_test.go}
    touch "$out"
  '';

  wrapper = pkgs.runCommand "test-wrapper" { } ''
    export HOME="$TMPDIR" XDG_CONFIG_HOME="$TMPDIR/config" RSH_CONFIG_DIR="$TMPDIR/other"
    cfg="$XDG_CONFIG_HOME/restnish/wrappers/restish/restish.json"
    test "$(${getExe figma} config path)" = "$(realpath "$cfg")"
    chmod 777 "$(dirname "$cfg")"
    echo invalid > "$cfg"
    ${getExe figma} --help >/dev/null
    cmp "$cfg" ${figma.configFile}
    test "$(stat -c %a "$cfg")" = 600
    test "$(stat -c %a "$(dirname "$cfg")")" = 700
    test ! -e "$XDG_CONFIG_HOME/restish/restish.json"
    touch "$out"
  '';
}
