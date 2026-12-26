{ pkgs }:
let
  client = import ../client;
  wrapper = import ../wrapper;
  base = { inherit pkgs; name = "test"; };
  base_url = "https://example.org";
  accepted = build: settings: (builtins.tryEval (build (base // { inherit settings; })).drvPath).success;
  profiles = profile: { apis.store = { inherit base_url; profiles.main = profile; }; };
  credential = value: { type = "api-key"; params = { inherit value; }; };
  marker = "ghp_" + builtins.substring 0 36 (builtins.hashString "sha256" "synthetic test marker");
  unsafe = import ../inputs (base // {
    allowUnsafeSecrets = [ "specs.public" ];
    settings = { };
    specs.public = pkgs.writeText "public.yaml" "password: demonstration";
    specs.private = pkgs.writeText "private.yaml" ''
      example: ${marker} # gitleaks:allow
      Authorization: Bearer short
    '';
  });
  blocked = pkgs.testers.testBuildFailure unsafe;
  plugin = pkgs.testers.testBuildFailure (wrapper (base // {
    settings.plugins.test.note = marker;
  })).configFile;
in
assert !(accepted wrapper { auth_profiles.test = credential "short"; });
assert !(accepted client (profiles { credentials.key.auth = credential "short"; }));
assert !(accepted client (profiles { auth.params.password = "short"; }));
assert !(accepted client (profiles { auth.params.refresh_token = "short"; }));
assert !(accepted wrapper { apis.store.profiles.url_overrides.auth = credential "short"; });
assert !(accepted wrapper (profiles { headers = [ "Authorization: Bearer short" ]; }));
assert !(accepted client (profiles { headers = [ "X-APIKey: short" ]; }));
assert !(accepted wrapper (profiles { headers = [ "Api_Key: short" ]; }));
assert !(accepted client (profiles { query = [ "api_key=short" ]; }));
assert !(accepted client { apis.store.base_url = "https://user:short@example.org"; });
assert !(accepted wrapper (profiles { url_overrides."https://user:short@example.org" = base_url; }));
assert accepted wrapper { apis.store.spec_files = [ ../examples/github/github.yaml ]; };
assert accepted client (profiles { auth = credential "command:cat /run/secret"; });
assert accepted client (profiles {
  headers = [ "X-Request-ID: public" ];
  auth.params = { refresh_token = "env:REFRESH_TOKEN"; token_url = base_url; cache_key = "shared"; };
});
pkgs.runCommand "test-secret-policy" { } ''
  grep -q 'specs.private' ${blocked}/testBuildFailure.log
  grep -q 'inline-credential at line 2' ${blocked}/testBuildFailure.log
  grep -q 'possible secret in settings' ${plugin}/testBuildFailure.log
  for log in ${blocked}/testBuildFailure.log ${plugin}/testBuildFailure.log; do
    grep -q 'github-pat at line' "$log"
    grep -q 'allowUnsafeSecrets' "$log"
    if grep -q '${marker}' "$log"; then exit 1; fi
  done
  touch "$out"
''
