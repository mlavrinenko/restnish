{ pkgs, name, settings, specs ? { }, promote ? null, allowUnsafeSecrets ? [ ] }:
let
  inherit (pkgs) lib restish;
  apis = settings.apis or { };
  specNames = builtins.attrNames specs;
  configFile = import ../inputs { inherit pkgs name settings specs allowUnsafeSecrets; };
  validAPI = api: builtins.isString (api.base_url or null) && api.base_url != "";
  validSpec = key:
    builtins.match "[a-zA-Z0-9][a-zA-Z0-9_-]*" key != null
    && apis ? ${key} && !(apis.${key} ? spec_url) && !(apis.${key} ? spec_files);
  packSpec = api: spec: ''
    spec=${lib.escapeShellArg spec}
    mkdir cmd/restnish/bundle/${api}
    hash=$(sha256sum < "$spec")
    gzip -n < "$spec" > "cmd/restnish/bundle/${api}/''${hash%% *}.gz"
  '';
in

assert lib.assertMsg (apis != { } && lib.all validAPI (builtins.attrValues apis))
  "restnish: provide settings.apis with a base_url for each API";
assert lib.assertMsg (lib.all validSpec specNames)
  "restnish: each spec needs a matching API (ASCII letters, digits, - or _) without spec_url or spec_files";
assert lib.assertMsg (promote == null || (specs ? ${promote} && builtins.attrNames apis == [ promote ]))
  "restnish: promote requires a single API with a bundled spec";

pkgs.buildGoModule (final: {
  pname = name;
  inherit (restish) src version;
  vendorHash = null;
  env.CGO_ENABLED = 0;
  allowedReferences = [ ];
  subPackages = [ "cmd/restnish" ];
  ldflags = lib.remove "-buildid=" restish.ldflags ++ [ "-X=main.name=${name}" ]
    ++ lib.optional (promote != null) "-X=main.promote=${promote}";

  postConfigure = ''
    # Use upstream Go's system lookups instead of nixpkgs' hardcoded store paths.
    tools=$(go env GOROOT)
    export GOROOT="$TMPDIR/goroot"
    mkdir "$GOROOT"
    tar -xf ${final.passthru.go.src} -C "$GOROOT" --strip-components=1
    ln -s "$tools/pkg" "$tools/bin" "$GOROOT/"

    ln -s ${restish.goModules} vendor
    mkdir -p cmd/restnish/bundle
    cp ${./.}/*.go cmd/restnish/
    cp ${configFile} cmd/restnish/settings.json
    ${lib.concatMapAttrsStringSep "\n" packSpec specs}
    {
      cat ${../LICENSE} LICENSE.md "$GOROOT/LICENSE"
      shopt -s globstar nullglob
      for file in vendor/**/{LICENSE*,COPYING*,NOTICE*}; do
        printf '\n\n--- %s ---\n\n' "$file"
        cat "$file"
      done
    } | gzip -n > cmd/restnish/bundle/licenses.gz
  '';

  installPhase = ''install -Dm755 "$GOPATH/bin/restnish" "$out/bin/${name}"'';
  meta.mainProgram = name;
  doCheck = false;
  doInstallCheck = pkgs.stdenv.buildPlatform.canExecute pkgs.stdenv.hostPlatform;
  installCheckPhase = ''
    export HOME="$TMPDIR/home"
    "$out/bin/${name}" --help >/dev/null
    ${lib.optionalString (promote == null && specNames != [ ]) ''
      "$out/bin/${name}" api sync ${lib.escapeShellArgs specNames} >/dev/null
    ''}
  '';
})
