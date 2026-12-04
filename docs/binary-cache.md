# Binary cache

The binary cache is automatically configured via [`nixConfig`](../flake.nix:12-19) in this flake, so Nix will prompt you to accept it when you first use this repo.

I'm running a Hydra CI to build the kernels and push them to my Attic binary cache. You can see the build status here: <https://hydra.lantian.pub/jobset/lantian/nix-cachyos-kernel>

Due to build capacity limitations, LTO variants of the less used kernels (`bmq`, `deckify`, `eevdf`, `hardened`, `rc`, `rt-bore`, `server`) are not built.

If you prefer to manually configure the binary cache (or are not using flakes), add the following config:

```nix
{
  nix.settings.substituters = [ "https://cache.lantian.pub/lantian" ];
  nix.settings.trusted-public-keys = [ "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=" ];
}
```

**Important:** As with all binary caches, after adding binary cache to your NixOS configuration, please apply your settings once before enabling CachyOS kernel, so that the binary cache settings can take effect.

## Alternative binary cache

> Disclaimer: I cannot guarantee the security or availability of these binary caches not maintained by me.

[@bahrom04](https://github.com/bahrom04) is also providing CachyOS kernel builds mirrored from this repo. See [#89](https://github.com/xddxdd/nix-cachyos-kernel/issues/89) for details.

```nix
{
  nix.settings.substituters = [ "https://cache.xinux.uz" ];
  nix.settings.trusted-public-keys = [ "cache.xinux.uz:BXCrtqejFjWzWEB9YuGB7X2MV4ttBur1N8BkwQRdH+0=" ];
}
```
