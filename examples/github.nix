{ pkgs, restnish }:
restnish.lib.mkClient {
  inherit pkgs;
  name = "repo-info";
  promote = "github";
  specs.github = ./github.yaml;
  settings.apis.github = {
    base_url = "https://api.github.com";
    profiles.personal.auth = {
      type = "api-key";
      params = {
        "in" = "header";
        name = "Authorization";
        value = "env:GITHUB_AUTHORIZATION";
      };
    };
  };
}
