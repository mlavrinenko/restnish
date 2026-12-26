# Set home-manager.extraSpecialArgs = { inherit restnish; } in your flake.
{ pkgs, restnish, ... }:
{
  home.packages = [
    restnish.packages.${pkgs.stdenv.hostPlatform.system}.github
    (restnish.lib.mkWrapper {
      inherit pkgs;
      name = "gh-api";
      settings.apis.github.base_url = "https://api.github.com";
    })
  ];
}
