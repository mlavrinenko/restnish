# Security

[Report vulnerabilities privately](https://github.com/mlavrinenko/restnish/security/advisories/new) with fake credentials only.

**Treat `settings` and `specs` as public** (Nix store, shipped binaries). Scans can miss secrets. Revoke exposed credentials even after a failed build.

```nix
params.value = "env:API_TOKEN";
# or: params.value = "command:cat /run/secrets/api-token";
```

Reviewed false positives only: `allowUnsafeSecrets = [ "specs.github" ];` skips one spec; `"settings"` skips all settings scans.
