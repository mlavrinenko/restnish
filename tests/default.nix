{ pkgs, github, figma, weather }:
let
  inherit (pkgs.lib) getExe optionalString;
  client = args: import ../client ({ inherit pkgs; } // args);
  api.base_url = "https://example.org";
  spec = ../examples/github/github.yaml;
  updated = pkgs.writeText "updated.json" (builtins.toJSON {
    openapi = "3.0.3";
    info = { title = "Projects"; version = "2"; };
    paths."/projects".get = {
      operationId = "list-projects";
      responses."200".description = "Projects";
    };
  });
  multi = client {
    name = "multi-test";
    settings.apis = { alpha = api; beta = api; };
    specs = { alpha = spec; beta = updated; };
  };
  plain = client { name = "plain-test"; settings.apis.plain = api; };
  upgraded = client {
    name = "repo-info";
    settings.apis.github.base_url = "https://api.github.com";
    specs.github = updated;
    promote = "github";
  };
  accepted = args: (builtins.tryEval (client ({
    name = "test";
    settings.apis.test = api;
    specs.test = spec;
  } // args)).drvPath).success;
in
assert accepted { promote = "test"; };
assert !(accepted { name = "../test"; });
assert !(accepted { settings.apis.test.base_url = ""; });
assert !(accepted { specs.missing = spec; });
assert !(accepted { settings.apis."bad.api" = api; specs."bad.api" = spec; });
assert !(accepted { settings.apis.test = api // { spec_url = api.base_url; }; });
assert !(accepted { settings.apis.test = api // { spec_files = [ "local.yaml" ]; }; });
assert !(accepted { promote = "missing"; });
assert !(accepted { promote = "test"; specs = { }; });
assert !(accepted { promote = "test"; settings.apis = { test = api; other = api; }; });
{
  inherit weather;
  secrets = import ./secrets.nix { inherit pkgs; };

  workflows = pkgs.runCommand "test-workflows" { } ''
    ${getExe pkgs.actionlint} ${../.github/workflows}/*.yml
    touch "$out"
  '';

  client = pkgs.runCommand "test-client" { nativeBuildInputs = [ pkgs.go ]; } ''
    cp ${getExe github} repo-info
    ${optionalString pkgs.stdenv.hostPlatform.isLinux ''
      ${getExe pkgs.file} repo-info | grep 'statically linked'
    ''}
    export CLIENT="$PWD/repo-info" HOME="$TMPDIR" CGO_ENABLED=0
    export MULTI=${getExe multi} PLAIN=${getExe plain} UPGRADED=${getExe upgraded}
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
