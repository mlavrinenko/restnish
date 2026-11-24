# restnish

Declarative [Restish](https://rest.sh) config for Nix.

```nix
inputs.restnish.url = "github:mlavrinenko/restnish";
```

```nix
packages.default = restnish.lib.mkRestishPackage {
  inherit pkgs;
  name = "restish";
  settings.apis.example.base_url = "https://api.example.com";
};
```

`settings` is passed to Restish as JSON. Keep secrets out of it. Use `env:NAME` or `command:cat /run/secrets/...`.

The wrapper is named `restnish` by default. Each run writes the config to `${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json` with mode `0600`, sets `RSH_CONFIG`, then runs `restish`. The generated config wins over `api connect` and `api set`. `mkRestish` returns `{ configFile, package; }` for your own activation; copy `configFile` with mode `0600`.

See `example/` for Figma with personal and work profiles plus a token-free API, and `example/home-manager.nix` for home-manager wiring. The example writes to your normal config path, so back it up or override `HOME` and `XDG_CONFIG_HOME`.

```bash
nix run ./example# -- demo types get-types-example
FIGMA_PERSONAL_TOKEN=... RSH_PROFILE=personal nix run ./example# -- figma users get-me
```

Select a profile with `-p NAME` when the spec cache is warm, or with `RSH_PROFILE` otherwise. Restish 2.3.0 drops global flags while loading a cold spec, and `api sync <api>` first also works.

No NixOS or home-manager required.
