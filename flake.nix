{
  description = "Nix library for declarative Restish configuration";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { nixpkgs, ... }: rec {
    lib = import ./lib.nix;

    checks = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        restish = lib.mkRestishPackage {
          inherit pkgs;
          name = "restish";
          settings.apis = { };
        };
      in
      {
        wrapper-runs = pkgs.runCommand "restnish-wrapper-runs" { nativeBuildInputs = [ restish ]; } ''
          export HOME="$TMPDIR/home" XDG_CONFIG_HOME="$TMPDIR/home/.config"

          restish --help >/dev/null
          cfg="$XDG_CONFIG_HOME/restish/restish.json"
          test -n "$(find "$cfg" -type f -perm 600 -print)"
          test "$(restish config path)" = "$(realpath "$cfg")"
          grep -q '"apis"' "$cfg"

          chmod 777 "$XDG_CONFIG_HOME/restish"
          restish --help >/dev/null
          test -n "$(find "$XDG_CONFIG_HOME/restish" -type d -perm 700 -print)"
          touch "$out"
        '';
      });
  };
}
