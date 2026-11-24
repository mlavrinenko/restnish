{
  description = "Nix library for declarative Restish configuration";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      lib = import ./lib.nix { lib = nixpkgs.lib; };

      checks = forAllSystems (system:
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
            mkdir -p "$HOME"

            restish --help >/dev/null

            cfg="$XDG_CONFIG_HOME/restish/restish.json"
            test -f "$cfg"
            test -n "$(find "$cfg" -perm 600 -print)"
            test "$(restish config path)" = "$cfg"
            touch "$out"
          '';
        });
    };
}
