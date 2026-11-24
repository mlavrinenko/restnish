{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    restnish = {
      # TODO: use github:mlavrinenko/restnish after the first push.
      url = "path:..";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, restnish, ... }:
    let
      mkAuth = value: {
        type = "api-key";
        params = { "in" = "header"; name = "X-Figma-Token"; value = value; };
      };
      mkProfile = auth: {
        credentials.PersonalAccessToken.auth_ref = auth;
        credentials.PlanAccessToken.auth_ref = auth;
      };
      settings = {
        apis.figma.base_url = "https://api.figma.com";
        apis.figma.spec_url = "https://raw.githubusercontent.com/figma/rest-api-spec/main/openapi/openapi.yaml";
        apis.figma.command_layout = "tags";
        apis.figma.profiles.personal = mkProfile "figma-personal";
        apis.figma.profiles.work = mkProfile "figma-work";
        apis.demo.base_url = "https://api.rest.sh";
        apis.demo.spec_url = "https://api.rest.sh/openapi.json";
        apis.demo.command_layout = "tags";
        auth_profiles.figma-personal = mkAuth "env:FIGMA_PERSONAL_TOKEN";
        auth_profiles.figma-work = mkAuth "env:FIGMA_WORK_TOKEN";
      };
    in
    {
      packages = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (system: {
        default = restnish.lib.mkRestishPackage {
          pkgs = nixpkgs.legacyPackages.${system};
          inherit settings;
          name = "restish";
        };
      });
    };
}
