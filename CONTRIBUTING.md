# Contributing

```sh
nix build .#github
nix flake check -L
nix flake check --no-build --all-systems
git diff --check
```

[Checks](tests/) run offline. The Go tests copy the client, clear `PATH` and serve GitHub requests on loopback. Linux also checks static linking. `--all-systems` evaluates the other targets; it doesn't run their tests.

## Updating nixpkgs

- [Client](client/): build inside `pkgs.restish.src` with `restish.goModules`. Check the [embedding API](https://rest.sh/docs/reference/embedding/), `internal/cli.ExitCodeError` and `internal/fileutil.AtomicWriteFile` on upgrades.
- Keep `CGO_ENABLED=0` and `allowedReferences = [ ]`. The matching upstream Go sources avoid nixpkgs' hardcoded paths to `iana-etc`, `mailcap` and `tzdata` even in static binaries.
- [Wrapper](wrapper/): Restish rejects store file permissions. Install the config atomically with mode `0600`; never overwrite the stock config.

## Live examples

```bash
nix run .#figma -- demo types get-types-example

# Restish 2.3.0 can drop -p during cold remote discovery.
read -rs FIGMA_PERSONAL_TOKEN && export FIGMA_PERSONAL_TOKEN
RSH_PROFILE=personal nix run .#figma -- figma users get-me
```
