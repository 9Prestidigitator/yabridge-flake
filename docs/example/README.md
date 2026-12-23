# Two Wine prefixes with Home Manager

[flake.nix](flake.nix) defines a standalone Home Manager configuration for x86-64 Linux. [yabridge.nix](yabridge.nix) contains the settings you can copy into an existing setup.

| Prefix | Location | Plugin discovery |
| --- | --- | --- |
| `general` | `~/.wine-audio` | Inherits the [five standard directories](../yabridge.md#first-sync). |
| `effects` | `~/.wine-effects` | Scans a custom VST2 directory plus the standard VST3 and CLAP directories. Excludes an archive folder and a helper DLL. |

Both prefixes share one registry and one set of Linux wrappers. The example preserves manual registrations and exclusions. Activation and successful installer runs sync the registry without forcing rewrites, pruning wrappers or launching Wine for verification.

## Adapt the example

For an existing setup, import both `yabridge-flake.homeModules.default` and `./yabridge.nix` in your Home Manager modules. For a standalone setup, copy both Nix files into a directory. Replace `your-user` in the configuration name, username and home directory, and use your existing Home Manager state version if applicable.

Before activating, review these settings in [yabridge.nix](yabridge.nix).

- **Wine and dependencies.** The example assumes you manage Wine separately. Set `wine.install = true;` to add the selected Wine to your profile. The runner always uses the module’s Wine. Uncomment `initialize` and `winetricks` under `effects` to provision that prefix during activation. Winetricks may download dependencies.
- **Discovery.** Match `effects.pluginPaths` to your installer destinations. Replace the sample paths in `ctl.blacklist` or use `[]`. The commented [CLI options](../yabridge.md#cli-configuration) show how to reset bridge discovery, select centralized VST2 wrappers and allow verification.
- **Plugin rules.** Replace the fictional Acme and Legacy names. The VST3 example gives one synth priority over the vendor pattern, while CLAP overrides the vendor group. Home Manager writes `yabridge.toml` under `~/.vst/yabridge`, `~/.vst3/yabridge` and `~/.clap/yabridge`. Back up existing files first, or remove `settings`, `settingsOrder` and `formats` to leave them unmanaged.
- **Optional patches.** The commented [patch examples](../yabridge.md#upstream-patches) apply to master-based builds. Supply your own patch file before enabling `extraPatches`.

## Build and try it

From the standalone example directory, build the generation and inspect the generated VST3 rules. Substitute your configuration name in both commands that use `your-user`.

```sh
nix build .#homeConfigurations.your-user.activationPackage
cat result/home-files/.vst3/yabridge/yabridge.toml
```

Close your DAWs before switching. The example leaves prefix initialization manual by default. Run `init` only for prefixes you need.

```sh
home-manager switch --flake .#your-user
yabridge-run list
yabridge-run effects status
yabridge-run effects init
yabridge-run effects "$HOME/Downloads/Setup.exe"
yabridgectl blacklist list
yabridgectl status
```

You can also choose **Run Windows Installer with yabridge** from the application menu and select a prefix. Use `yabridge-run effects winetricks` to open Winetricks for that prefix. If an installer starts a child process and exits early, run `yabridge-run effects sync` when installation finishes.

Rescan the [wrapper directories](../yabridge.md#first-sync) in your DAW. Review [cleanup safeguards](../yabridge.md#activation-and-cleanup) before enabling pruning across the shared registry.
