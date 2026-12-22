# yabridge-flake

Declarative [yabridge](https://github.com/robbert-vdh/yabridge) packages and Home Manager configuration for running Windows audio plugins in Linux DAWs.

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="docs/example/README.md">Example configuration</a> ·
  <a href="docs/yabridge.md#option-reference">Options</a> ·
  <a href="docs/yabridge.md#upstream-patches">Upstream patches</a>
</p>

Manage Wine prefixes, install [Winetricks dependencies](docs/yabridge.md#winetricks-dependencies) and sync Windows VST2, VST3 and CLAP plugins for your user. REAPER, Bitwig and other native Linux DAWs can share the same wrappers. The module runs on `x86_64-linux` and ignores settings on ARM Linux and macOS.

## Quick start

Add the flake to your inputs.

```nix
{
  inputs.yabridge-flake = {
    url = "github:9Prestidigitator/yabridge-flake";
    inputs.nixpkgs.follows = "nixpkgs";
  };
}
```

Import the module in your Home Manager configuration. This example assumes you pass `inputs` through `extraSpecialArgs`. The [standalone example](docs/example/flake.nix) shows how to import it directly in a flake.

```nix
{ inputs, ... }: {
  imports = [ inputs.yabridge-flake.homeModules.default ];
  programs.yabridge.enable = true;
}
```

The default configuration uses pinned master, adds Wine to your profile and registers five [plugin directories](docs/yabridge.md#first-sync) under `~/.wine`. It leaves automatic prefix initialization and pruning off. Close your DAWs before activation. To use a dedicated audio prefix or manage Wine separately, see the [named prefix example](docs/example/yabridge.nix).

After activation, check the default prefix. Run `init` to create it if needed.

```sh
yabridge-run default status
yabridge-run default init
yabridge-run default --sync "$HOME/Downloads/Setup.exe"
yabridgectl status
```

Rescan `~/.vst/yabridge`, `~/.vst3/yabridge` and `~/.clap/yabridge` in your DAW. The [installer guide](docs/yabridge.md#run-windows-installers) covers MSI packages, CMD scripts and desktop integration.

## Packages

| Variant | Bridge | CLI |
| --- | --- | --- |
| Pinned master | `yabridge-git` (default) | `yabridgectl-git` |
| Stable | `yabridge` | `yabridgectl` |
| Experimental | `yabridge-experimental` | `yabridgectl-experimental` |
| ARA | `yabridge-ara` | `yabridgectl-ara` |

Build the bridge and CLI directly from this checkout on x86-64 Linux.

```sh
nix build --no-link .#yabridge-git .#yabridgectl-git
```

The standalone CLI uses upstream pruning behavior. Home Manager adds [guarded cleanup](docs/yabridge.md#activation-and-cleanup) and the prefix-aware runner. See [Choose a build](docs/yabridge.md#choose-a-build) for Wine versions and optional patches.

## Home Manager modules

`homeModules.default` and `homeModules.yabridge` expose `programs.yabridge`. Both are also available under `homeManagerModules`.

[reaper-flake](https://github.com/9Prestidigitator/reaper-flake) and yabridge-flake are independent. To use both, import each flake's default Home Manager module and enable `programs.reaper` and `programs.yabridge`. REAPER scans the standard user plugin paths by default.

To keep an existing `programs.reaper.yabridge` configuration, also import `reaper-flake.homeModules.yabridge`. See the [REAPER migration guide](https://github.com/9Prestidigitator/reaper-flake/blob/main/docs/yabridge.md#migrating-an-existing-configuration).

## Development

```sh
nix develop
nix flake check
```

The checks exercise the runner, registration, sync and pruning in an isolated home and verify that unsupported platforms ignore the module. See [verification](docs/yabridge.md#verification) for individual builds.
