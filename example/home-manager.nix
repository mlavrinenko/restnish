{ config, lib, pkgs, restnish, ... }:
let
  restish = restnish.lib.mkRestish {
    inherit pkgs;
    settings.apis.example.base_url = "https://api.example.com";
  };
  cfg = "${config.xdg.configHome}/restish/restish.json";
in
{
  home.activation.restnish = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    install -Dm600 ${restish.configFile} "${cfg}"
  '';

  home.sessionVariables.RSH_CONFIG = cfg;
  home.packages = [ pkgs.restish ];
}
