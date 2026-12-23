<p align="center">
  <img src="docs/assets/banner.png" alt="yabridge-flake logo with a Nix snowflake inside a gear" width="960">
</p>

# yabridge-flake

Declarative [yabridge](https://github.com/robbert-vdh/yabridge) packages and Home Manager configuration for Windows audio plugins on Linux.

[![yabridge master 7529c2d](https://img.shields.io/badge/yabridge-7529c2d-informational)](https://github.com/robbert-vdh/yabridge/commit/7529c2d67330f7507649e903ce90782b58153a95)

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#what-it-supports">Features</a> ·
  <a href="docs/example/README.md">Example configuration</a> ·
  <a href="#packages">Packages</a> ·
  <a href="docs/yabridge.md#option-reference">Option reference</a>
</p>

yabridge-flake lets you run Windows VST2, VST3 and CLAP plugins in REAPER, Bitwig and other native Linux DAWs. Declare where your plugins live, which Windows runtimes they need and which build of yabridge to use. All your DAWs can scan the same wrappers.

For example, once you've configured a prefix called `instruments`, one command runs the installer in that prefix and syncs the new plugins after it exits successfully.

```sh
yabridge-run instruments "$HOME/Downloads/Synth Setup.exe"
```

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

Import `yabridge-flake.homeModules.default` in your Home Manager configuration. If you already use `~/.wine`, the only setting you need is `programs.yabridge.enable = true;`.

For a dedicated audio prefix, a complete standalone Home Manager flake could look like this.

```nix
{
  description = "Home Manager configuration with yabridge";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    yabridge-flake = {
      url = "github:9Prestidigitator/yabridge-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { nixpkgs, home-manager, yabridge-flake, ... }: {
    homeConfigurations.your-user = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        yabridge-flake.homeModules.default
        ({ config, ... }: {
          home = {
            username = "your-user";
            homeDirectory = "/home/your-user";
            stateVersion = "26.05";
          };

          programs.yabridge = {
            enable = true;
            prefixes.instruments = {
              path = "${config.home.homeDirectory}/.wine-instruments";
              initialize = true;
            };
            runner.desktop.enable = true;
          };
        })
      ];
    };
  };
}
```

Replace `your-user` and the home directory with your own values. Close your DAWs, then activate with `home-manager switch --flake .#your-user`. The example adds Wine to your profile, initializes the instruments prefix if needed and registers the [five standard plugin directories](docs/yabridge.md#first-sync).

Replace the example installer path above with your own and run the command. Then check `yabridgectl status` and rescan plugins in your DAW. The default wrapper directories are `~/.vst/yabridge`, `~/.vst3/yabridge` and `~/.clap/yabridge`.

For a setup that uses an existing Wine installation, see the [modular example flake](docs/example/README.md).

## What it supports

- Windows VST2, VST3 and CLAP plugins on **x86-64 Linux**.
- [Multiple Wine prefixes](#multiple-wine-prefixes) with separate plugin directories and ordered Winetricks dependencies.
- [EXE, MSI and CMD installers](#installers-and-wine-tools) from the terminal or a graphical prefix picker, with optional sync after installation.
- Wine configuration, Registry Editor, Explorer and interactive shells in a selected prefix.
- [Stable, pinned master, experimental and ARA packages](#packages), plus individual upstream fixes and local patches.
- [Per-plugin configuration](#per-plugin-settings) with ordered filename patterns and shared plugin host processes.
- [Plugin registration and cleanup](#configuration-model) that can coexist with manually registered paths.

Home Manager ignores yabridge settings on ARM Linux and Apple silicon macOS. You can keep the same module imports across machines.

## Multiple Wine prefixes

This Home Manager module gives instruments and effects separate Windows environments. It installs fonts and a Visual C++ runtime for the instruments and scans a custom VST2 directory for effects. Use it in place of the quick start’s yabridge settings.

```nix
{ config, ... }: {
  programs.yabridge = {
    enable = true;

    prefixes = {
      instruments = {
        path = "${config.home.homeDirectory}/.wine-instruments";
        initialize = true;
        winetricks = [ "corefonts" "vcrun2022" ];
      };

      effects = {
        path = "${config.home.homeDirectory}/.wine-effects";
        initialize = true;
        pluginPaths = [
          "drive_c/Audio/VST2"
          "drive_c/Program Files/Common Files/VST3"
          "drive_c/Program Files/Common Files/CLAP"
        ];
      };
    };

    runner = {
      autoSync = true;
      desktop.enable = true;
      winetricks.enable = true;
    };
  };
}
```

Named prefixes replace the default prefix declaration. Manual registrations remain in place. Here `instruments` inherits the five standard directories and `effects` uses only its three listed paths. Existing initialized prefixes are preserved.

- **Already have Wine installed?** Set `wine.install = false;` to keep it out of your Home Manager package list. The bridge and runner still use [`wine.package`](docs/yabridge.md#manage-wine-separately) internally.
- **Only need one prefix?** Use `wine.prefix`, `wine.initialize` and `wine.winetricks` instead of named prefixes.
- **Adding a runtime later?** Activation skips verbs recorded in the prefix’s Winetricks log. Removing a declaration leaves installed files in place. [Winetricks installers](docs/yabridge.md#winetricks-dependencies) may download files or require interaction.

## Installers and Wine tools

With the configuration above, choose **Open With → Run Windows Installer with yabridge** in your file manager, then select `instruments` or `effects`. The same picker is available from the application menu.

From a terminal, use the prefix name directly. Bash, Zsh and Fish completions are included.

```sh
yabridge-run list
yabridge-run instruments status
yabridge-run instruments "$HOME/Downloads/Synth Setup.exe"
yabridge-run effects "$HOME/Downloads/Effects.msi" /quiet
yabridge-run effects --no-sync "$HOME/Downloads/Configure.cmd"
```

| Command | Use it to |
| --- | --- |
| `yabridge-run instruments winecfg` | Change Wine settings for the instruments prefix. |
| `yabridge-run effects winetricks` | Open Winetricks for the effects prefix. |
| `yabridge-run effects shell` | Start a shell with Wine and `WINEPREFIX` already set. |
| `yabridge-run effects sync` | Register this prefix’s paths and sync the shared registry after a manual install. |

`runner.autoSync` defaults to `sync.enable` (on). Set it to `false` to skip automatic installer sync. Use `--sync` or `--no-sync` before the filename to override it once. Runner sync honors `sync.force` and `sync.prune` across all registered directories. See the [command reference](docs/yabridge.md#run-windows-installers) for `regedit`, `explorer`, `stop` and installer arguments.

## Packages

| `variant` | What you get | Bridge and CLI packages |
| --- | --- | --- |
| `"git"` (default) | Pinned upstream master with Wine Staging | `yabridge-git`, `yabridgectl-git` |
| `"stable"` | The nixpkgs release with its matching Wine build | `yabridge`, `yabridgectl` |
| `"experimental"` | Pinned master with fixes for REAPER gain reduction queries, blank KWin editors and VST3 resize hangs | `yabridge-experimental`, `yabridgectl-experimental` |
| `"ara"` | Experimental ARA2 support for VST3 plugins | `yabridge-ara`, `yabridgectl-ara` |

### Individual upstream patches

If a plugin editor opens blank under KWin, you can try the initial repaint fix on its own.

```nix
{
  programs.yabridge = {
    enable = true;
    variant = "git";
    pullRequests = [ 526 ];
    # extraPatches = [ ./my-bridge-fix.patch ];
  };
}
```

The [patch catalogue](docs/yabridge.md#upstream-patches) explains each supported PR and which builds include it. Patches require a master-based variant. Those builds support 64-bit Windows plugins only. Test ARA project save and recall on a copy.

To use the packages without Home Manager, build them directly from this checkout. The flake’s default package is `yabridge-git`.

```sh
nix build --no-link .#yabridge-git .#yabridgectl-git
```

## Per-plugin settings

For example, group a vendor’s VST3 plugins together, but give one instrument its own group. The first matching rule wins, so put the specific name first.

```nix
{
  programs.yabridge = {
    enable = true;
    formats.vst3 = {
      settings = {
        "Acme Synth.vst3".group = "synth";
        "Acme*.vst3".group = "acme";
      };
      settingsOrder = [ "Acme Synth.vst3" ];
    };
  };
}
```

Replace the example names with your plugin filenames. Home Manager writes [`yabridge.toml`](docs/yabridge.md#prefixes-and-settings) in the VST3 wrapper directory for this example. Top-level `settings` apply to all formats. Use `formats.vst2`, `formats.vst3` or `formats.clap` to override individual rules. Move existing files aside before enabling this feature.

## Configuration model

Activation initializes requested prefixes, installs missing Winetricks verbs, updates `~/.config/yabridgectl/config.toml` and syncs wrappers. The runner sets `WINEPREFIX` only for the selected command.

Use these commands to distinguish a missing search path from a plugin that still needs a wrapper.

```sh
yabridge-run instruments status  # Which declared directories exist?
yabridgectl list                # Which directories are registered?
yabridgectl status              # Which plugins have wrappers?
```

Home Manager registers declared paths even before an installer creates them. It preserves manual registrations and exclusions by default. [CLI configuration](docs/yabridge.md#cli-configuration) covers the bridge path, VST2 layout, blacklist and verification policy.

| Option | Default | Effect |
| --- | --- | --- |
| `sync.enable` | `true` | Sync during activation and by default after successful installer runs. |
| `sync.verify` | `false` | Allow CLI verification during activation and runner sync unless disabled by the persistent CLI setting. |
| `sync.verbose` | `false` | Show per-plugin sync decisions. |
| `sync.force` | `false` | Rewrite unchanged wrappers, for example after a repair. |
| `sync.prune` | `false` | Remove verified orphaned centralized wrappers after a successful sync. |
| `managePluginPathsExclusively` | `false` | Unregister undeclared directories during activation, including manual registrations. |

**Cleanup affects every DAW using these wrappers.** The Home Manager CLI checks the bridge binary and Windows link before removing a wrapper. Standalone CLI packages use upstream pruning behavior. Review [cleanup safeguards](docs/yabridge.md#activation-and-cleanup) and [exclusive registration](docs/yabridge.md#exclusive-plugin-directories) before enabling either.

### Home Manager modules

`homeModules.default` and `homeModules.yabridge` expose `programs.yabridge`. Both are also available under `homeManagerModules`.

[reaper-flake](https://github.com/9Prestidigitator/reaper-flake) and yabridge-flake are independent. To use both, import each flake's default Home Manager module and enable `programs.reaper` and `programs.yabridge`. REAPER scans the standard user plugin paths by default.

To keep an existing `programs.reaper.yabridge` configuration, also import `reaper-flake.homeModules.yabridge`. See the [REAPER migration guide](https://github.com/9Prestidigitator/reaper-flake/blob/main/docs/yabridge.md#migrating-an-existing-configuration).

## Further Documentation

- [Modular example flake](docs/example/README.md)
- [Home Manager option reference](docs/yabridge.md#option-reference)
- [Wine prefixes and Winetricks dependencies](docs/yabridge.md#winetricks-dependencies)
- [Installer commands and desktop integration](docs/yabridge.md#run-windows-installers)
- [Upstream patches and their effects](docs/yabridge.md#upstream-patches)
- [Activation and cleanup safeguards](docs/yabridge.md#activation-and-cleanup)

## Known issues

- The master-based builds disable the 32-bit plugin host. Adding `Program Files (x86)` search paths does not enable 32-bit plugins.
- Some installers start a child process and exit early. If automatic sync runs too soon, wait for installation to finish and run `yabridge-run instruments sync`.
- Copies of the same plugin in different prefixes can compete for one wrapper. Check `yabridgectl list` for old directories before enabling exclusive registration.
- Home Manager rollbacks leave Wine prefix contents in place. Back up important prefixes before switching Wine builds.

## Development

```sh
nix develop
nix flake check
```

The checks exercise the runner, registration, sync and pruning in an isolated home and verify that unsupported platforms ignore the module. See [verification](docs/yabridge.md#verification) for individual builds.
