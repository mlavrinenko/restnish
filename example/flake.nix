{
  description = "restnish example with Figma profiles and a token-free API";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    restnish = {
      url = "path:.."; # Replace with github:you/restnish in your own project.
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, restnish, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      settings = {
        apis.figma = {
          base_url = "https://api.figma.com";
          spec_url = "https://raw.githubusercontent.com/figma/rest-api-spec/main/openapi/openapi.yaml";
          command_layout = "tags";
          profiles = {
            personal.credentials = {
              PersonalAccessToken.auth_ref = "figma-personal";
              PlanAccessToken.auth_ref = "figma-personal";
            };
            work.credentials = {
              PersonalAccessToken.auth_ref = "figma-work";
              PlanAccessToken.auth_ref = "figma-work";
            };
          };
        };

        apis.demo = {
          base_url = "https://api.rest.sh";
          spec_url = "https://api.rest.sh/openapi.json";
          command_layout = "tags";
          profiles.default = { };
        };

        auth_profiles = {
          figma-personal = {
            type = "api-key";
            params = {
              "in" = "header";
              name = "X-Figma-Token";
              value = "env:FIGMA_PERSONAL_TOKEN";
              # For sops: value = "command:cat /run/secrets/figma/personal";
            };
          };
          figma-work = {
            type = "api-key";
            params = {
              "in" = "header";
              name = "X-Figma-Token";
              value = "env:FIGMA_WORK_TOKEN";
              # For sops: value = "command:cat /run/secrets/figma/work";
            };
          };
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
