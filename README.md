# restnish

Build standalone [Restish](https://rest.sh/) clients or configure Restish with Nix.

```sh
nix run github:mlavrinenko/restnish/v0.1.0#github -- get-repo rest-sh restish -f body.full_name -o json
nix run github:mlavrinenko/restnish/v0.1.0#figma -- api list

# Ship only result/bin/weather.
nix build github:mlavrinenko/restnish/v0.1.0#weather
./result/bin/weather get-v1-forecast --help
```

## Your flake

```nix
{
  inputs.restnish.url = "github:mlavrinenko/restnish/v0.1.0";
  inputs.nixpkgs.follows = "restnish/nixpkgs";

  outputs = { nixpkgs, restnish, ... }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
      settings.apis.github.base_url = "https://api.github.com";
    in {
      packages.${system} = {
        default = restnish.lib.mkClient {
          inherit pkgs settings;
          name = "repo";
          specs.github = "${restnish}/examples/github/github.yaml";
          promote = "github"; # repo get-repo instead of repo github get-repo
        };

        local = restnish.lib.mkWrapper {
          inherit pkgs settings;
          name = "gh-api"; # private config replaced on each run
        };
      };
    };
}
```

Only the [pinned nixpkgs](flake.lock) is tested.

[Settings](https://rest.sh/docs/reference/config/) · [Local overrides](https://rest.sh/docs/reference/embedding/#bundled-defaults) · [Runtime credentials & security](SECURITY.md)

[GitHub](examples/github/) · [Open-Meteo](examples/weather.nix) · [Figma profiles](examples/figma.nix) · [Home Manager](examples/home-manager.nix)
