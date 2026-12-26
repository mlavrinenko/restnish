{ pkgs, restnish }:
let
  profile = auth_ref: {
    credentials.PersonalAccessToken = { inherit auth_ref; };
    credentials.PlanAccessToken = { inherit auth_ref; };
  };
  token = value: {
    type = "api-key";
    params = { "in" = "header"; name = "X-Figma-Token"; inherit value; };
  };
in
restnish.lib.mkWrapper {
  inherit pkgs;
  name = "restish";
  settings = {
    apis.figma = {
      base_url = "https://api.figma.com";
      spec_url = "https://raw.githubusercontent.com/figma/rest-api-spec/main/openapi/openapi.yaml";
      command_layout = "tags";
      profiles.personal = profile "personal";
      profiles.work = profile "work";
    };
    apis.demo = {
      base_url = "https://api.rest.sh";
      spec_url = "https://api.rest.sh/openapi.json";
      command_layout = "tags";
    };
    auth_profiles.personal = token "env:FIGMA_PERSONAL_TOKEN";
    auth_profiles.work = token "env:FIGMA_WORK_TOKEN";
  };
}
