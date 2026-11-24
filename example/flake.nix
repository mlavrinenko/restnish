{
  description = "restnish example with Figma profiles and a token-free API";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    restnish = {
      url = "path:..";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, restnish, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      mkFigmaAuth = value: {
        type = "api-key";
        params = {
          "in" = "header";
          name = "X-Figma-Token";
          value = value;
        };
      };

      mkFigmaProfile = auth: {
        credentials = {
          PersonalAccessToken.auth_ref = auth;
          PlanAccessToken.auth_ref = auth;
        };
      };

      settings = {
        apis.figma = {
          base_url = "https://api.figma.com";
          spec_url = "https://raw.githubusercontent.com/figma/rest-api-spec/main/openapi/openapi.yaml";
          command_layout = "tags";
          profiles = {
            personal = mkFigmaProfile "figma-personal";
            work = mkFigmaProfile "figma-work";
          };
        };

        apis.demo = {
          base_url = "https://api.rest.sh";
          spec_url = "https://api.rest.sh/openapi.json";
          command_layout = "tags";
          profiles.default = { };
        };

        auth_profiles = {
          figma-personal = mkFigmaAuth "env:FIGMA_PERSONAL_TOKEN";
          figma-work = mkFigmaAuth "env:FIGMA_WORK_TOKEN";
        };
      };
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = restnish.lib.mkRestishPackage {
            inherit pkgs settings;
            name = "restish";
          };
        });

      devShells = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = [ self.packages.${system}.default ];
          };
        });
    };
}
