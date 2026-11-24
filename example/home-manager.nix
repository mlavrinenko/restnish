# Minimal home-manager wiring. See flake.nix for the two-service example.
{ config, lib, pkgs, restnish, ... }:
let
  restish = restnish.lib.mkRestish {
    inherit pkgs;
    settings = {
      apis.example.base_url = "https://api.example.com";
    };
  };
in
{
  home.activation.restnish = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    install -d -m 700 "${config.xdg.configHome}/restish"
    install -m 600 ${restish.configFile} "${config.xdg.configHome}/restish/restish.json"
  '';

  home.sessionVariables.RSH_CONFIG = "${config.xdg.configHome}/restish/restish.json";

  home.packages = [ pkgs.restish ];
}
