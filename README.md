# restnish

Build a single-file [Restish](https://rest.sh/) CLI or configure Restish locally with Nix.

```bash
# Ship only result/bin/repo-info for this platform. No Nix or Restish required.
nix build .#github
./result/bin/repo-info get-repo --help
./result/bin/repo-info get-repo rest-sh restish -f body.full_name -o json
# "rest-sh/restish"

# Private, writable config and cache: restnish/<name>/ under the OS user directories.
./result/bin/repo-info restish config path
./result/bin/repo-info --licenses

# Nix-managed Restish. Its private config is replaced on each run.
nix run .#figma -- config path
nix run .#figma -- api list
```

## Credentials and local changes

Treat `settings` and `specs` as public. Nix can copy them to the store before checks run, and `mkClient` embeds them in the executable. Use runtime auth parameters such as `value = "env:API_TOKEN";` or `value = "command:cat /run/secrets/api-token";` instead of literal credentials. See the [GitHub profile](examples/github.nix).

The checks catch common mistakes, not every secret. For a reviewed false positive, `allowUnsafeSecrets = [ "specs.github" ];` skips scanning just that spec. `"settings"` skips secret checks for **all** settings.

`mkClient` uses [Restish's bundled defaults](https://rest.sh/docs/reference/embedding/). A local entry with the same API or auth-profile name **replaces the whole entry**. Even setting one local profile under `apis.github` hides the bundled URL and spec. Remove the local `apis.github` entry to restore the bundled commands. `mkWrapper` instead replaces its config on every run.

## Your flake

[`settings`: Restish v2 JSON as Nix](https://rest.sh/docs/reference/config/) · [OpenAPI → commands](https://rest.sh/docs/reference/openapi-cli-integration/) · [Profiles](https://rest.sh/docs/reference/profiles/)

```nix
{
  inputs.restnish.url = "path:./restnish"; # local checkout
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
          # Optional: self-contained OpenAPI 3.x YAML or JSON instead of spec_url/spec_files.
          specs.github = ./restnish/examples/github.yaml;
          # One bundled API: repo get-repo instead of repo github get-repo.
          promote = "github";
        };

        local = restnish.lib.mkWrapper {
          inherit pkgs settings;
          name = "gh-api"; # default: restnish
        };
      };
    };
}
```

```bash
nix run . -- get-repo rest-sh restish
nix run .#local -- get github/repos/rest-sh/restish
```

[GitHub example](examples/github.nix) · [Figma example](examples/figma.nix)
