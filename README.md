# restnish

Nix library for declarative Restish config.

```nix
inputs.restnish.url = "github:mlavrinenko/restnish";
inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
```

```nix
restnish.lib.mkRestishPackage {
  inherit pkgs;
  settings.apis.example.base_url = "https://api.example.com";
}
```

`settings` is Restish config. Keep secrets out of it. Use `env:NAME` or `command:...`, for example `command:cat /run/secrets/figma/personal`. `api auth inspect` prints resolved secrets, so keep its output out of logs.

The package is a wrapper named `restnish` by default. Set `name = "restish"` to own the command. It writes the config to `${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json` with mode `0600`, sets `RSH_CONFIG`, then runs `restish`. The generated config wins over `api connect` and `api set`.

The example writes to your normal Restish config path. Back it up or point `HOME` and `XDG_CONFIG_HOME` at temporary directories before running it.

```bash
export FIGMA_PERSONAL_TOKEN=...
nix run ./example# -- demo types get-types-example
RSH_PROFILE=personal nix run ./example# -- figma users get-me
```

Restish 2.3.0 drops global flags while loading a cold spec. `RSH_PROFILE` works cold. Run `restish api sync figma` before relying on other flags or when you need the full command tree.

Exports `mkConfigFile`, `mkWrapper`, `mkRestish`, and `mkRestishPackage`.

Restish 2.x is required. Pin nixpkgs-unstable. See `example/` for Figma with two profiles and a token-free API, and `example/home-manager.nix` for optional home-manager wiring.

No NixOS or home-manager required.
