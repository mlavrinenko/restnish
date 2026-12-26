{ pkgs, name, settings, specs ? null, allowUnsafeSecrets ? [ ] }:
let
  inherit (pkgs) lib;
  json = builtins.toJSON settings;
  allowed = input: builtins.elem input allowUnsafeSecrets;
  warning = input: location: ''
    restnish: possible secret in ${location}. Remove it and use an auth parameter such as "env:API_TOKEN".
    Rotate real credentials: Nix may already have copied the input to the store.
    For reviewed public data only: allowUnsafeSecrets = [ "${input}" ];
  '';

  # Reject even short credentials before creating a derivation containing the JSON.
  # Check override keys and values together, but still descend into an API,
  # profile or credential that happens to be named "url_overrides".
  isOverrides = path: lib.toLower (lib.last path) == "url_overrides"
    && lib.toLower (builtins.head path) == "apis"
    && (builtins.length path == 3
      || (builtins.length path == 5 && lib.toLower (builtins.elemAt path 2) == "profiles"));
  descend = path: v: !lib.isDerivation v && !isOverrides path;
  checks = lib.mapAttrsToListRecursiveCond descend check settings;
  check = path: value:
    let
      field = lib.toLower (lib.last path);
      values = if isOverrides path && builtins.isAttrs value
        then builtins.attrNames value ++ builtins.attrValues value else lib.toList value;
      matches = regex: lib.any (v: builtins.isString v && builtins.match regex (lib.toLower v) != null) values;
      secretParam = builtins.elem "params" (map lib.toLower path)
        && builtins.match "([a-z0-9_-]+[-_])?(token|password|secret)|api[-_]?key|access_key|private_key|redirect_key|value" field != null;
      runtime = builtins.isString value
        && builtins.match "env:[a-zA-Z_][a-zA-Z0-9_]*|command:[[:space:]]*[^[:space:]].*" value != null;
      header = field == "headers"
        && matches "[[:space:]]*([a-z0-9_-]+[-_])?(authorization|cookie|api[-_]?key|subscription[-_]?key|token|secret)[[:space:]]*:.*";
      url = (lib.hasSuffix "_url" field || builtins.elem field [ "query" "spec_files" "url_overrides" ])
        && matches "(https?://[^/?#[:space:]]+@.*|(.*[?&])?([a-z0-9_-]+[-_])?(token|api[-_]?key|key|password|secret|auth)=.+)";
    in
    if (secretParam && value != "" && !runtime) || header || url
    then throw (warning "settings" "settings.${lib.showAttrPath path}") else true;

  # Never include matching lines or credential values in Nix build logs.
  report = pkgs.writeText "findings.tmpl" "{{range .}}{{.RuleID}} at line {{.StartLine}}, column {{.StartColumn}}\n{{end}}";
  scan = input: file: lib.optionalString (!allowed input) ''
    ${lib.getExe pkgs.buildPackages.gitleaks} stdin --no-banner --log-level error --redact \
      --ignore-gitleaks-allow --exit-code 23 --report-format template --report-template ${report} \
      --report-path - ${lib.optionalString (input != "settings") "--config ${./specs.toml}"} < ${file} || {
      if [ "$?" = 23 ]; then
        echo ${lib.escapeShellArg (warning input input)} >&2
      else
        echo 'restnish: Gitleaks could not scan ${input}; refusing to package unchecked data.' >&2
      fi
      exit 1
    }
  '';
in
assert lib.assertMsg (builtins.match "[a-zA-Z0-9][a-zA-Z0-9._-]*" name != null)
  "restnish: expected a simple executable name";
assert allowed "settings" || lib.all lib.id checks;
assert lib.assertMsg (specs == null || !(lib.hasInfix "${builtins.storeDir}/" json))
  "restnish: settings must not reference the Nix store; pass OpenAPI files via specs";
pkgs.writeTextFile {
  name = "restish.json";
  text = json;
  checkPhase = scan "settings" ''"$target"'' + lib.optionalString (specs != null)
    (lib.concatMapAttrsStringSep "\n" (api: spec: scan "specs.${api}" (lib.escapeShellArg spec)) specs);
}
