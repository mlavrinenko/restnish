{
  description = "Standalone API clients and declarative Restish wrappers";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      eachSystem = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
    in
    {
      lib = {
        mkClient = import ./client;
        mkWrapper = import ./wrapper;
      };

      packages = eachSystem (system:
        let
          example = path: import path { pkgs = nixpkgs.legacyPackages.${system}; restnish = self; };
        in
        {
          github = example ./examples/github;
          figma = example ./examples/figma.nix;
          weather = example ./examples/weather.nix;
        });

      checks = eachSystem (system: import ./tests {
        pkgs = nixpkgs.legacyPackages.${system};
        inherit (self.packages.${system}) github figma weather;
      });
    };
}
