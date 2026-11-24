# restnish

Nix library for declarative Restish config.

```nix
inputs.restnish.url = "github:you/restnish";
inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
```

```nix
restnish.lib.mkRestishPackage {
  inherit pkgs;
  settings = {
    apis.example.base_url = "https://api.example.com";
  };
}
```

`settings` is Restish config. Keep secrets out of it. Use `env:NAME` or `command:...`.

The package is a wrapper named `restnish` by default. Set `name = "restish"` to own the command. It writes the config to `${XDG_CONFIG_HOME:-$HOME/.config}/restish/restish.json` with mode `0600`, sets `RSH_CONFIG`, then runs `restish`. The generated config wins over `api connect` and `api set`.

Generated commands are loaded per API. Run `restish api sync <api>` once when you need the full command tree for that API.

Other outputs are `mkConfigFile`, `mkWrapper`, and `mkRestish`.

Restish 2.x is required. Pin nixpkgs-unstable. See `example/` for Figma with two profiles and a token-free API.

No NixOS or home-manager required.
