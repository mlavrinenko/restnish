{
  description = "Nix library for declarative Restish configuration";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
    in
    {
      lib = import ./lib.nix { lib = nixpkgs.lib; };

      checks = nixpkgs.lib.genAttrs systems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          settings = { apis = { }; };
          configFile = self.lib.mkConfigFile { inherit pkgs settings; };
          package = self.lib.mkRestishPackage {
            inherit pkgs settings;
            name = "restish";
          };
        in
        {
          inherit configFile package;

          wrapper-runs = pkgs.runCommand "restnish-wrapper-runs" {
            nativeBuildInputs = [ package ];
          } ''
            export HOME="$TMPDIR/home"
            export XDG_CONFIG_HOME="$HOME/.config"

            restish --help >/dev/null
            cfg="$XDG_CONFIG_HOME/restish/restish.json"
            test -f "$cfg"
            test -n "$(find "$cfg" -perm 600 -print)"
            test -n "$(find "$XDG_CONFIG_HOME/restish" -type d -perm 700 -print)"
            test "$(restish config path)" = "$cfg"

            rm -rf "$XDG_CONFIG_HOME/restish"
            mkdir -p "$XDG_CONFIG_HOME/restish"
            chmod 777 "$XDG_CONFIG_HOME/restish"
            restish --help >/dev/null
            test -n "$(find "$XDG_CONFIG_HOME/restish" -type d -perm 755 -print)"
            touch "$out"
          '';
        });
    };
}
