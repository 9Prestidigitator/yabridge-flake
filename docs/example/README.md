# Example configuration

[flake.nix](flake.nix) defines a standalone Home Manager configuration. [yabridge.nix](yabridge.nix) uses a named prefix at `~/.wine-audio`, assumes you install Wine separately and leaves automatic pruning off.

For an existing Home Manager setup, import `yabridge-flake.homeModules.default` and copy the settings from `yabridge.nix`. Remove `wine.install = false;` to add Wine to your profile. Set `prefixes.general.initialize = true;` to initialize an absent or empty prefix during activation.

To try the standalone example, copy both Nix files into a directory and change the username and home directory. Build the generation before activating it.

```sh
nix build .#homeConfigurations.your-user.activationPackage
```

After activation, check the prefix and install a plugin.

```sh
yabridge-run general status
yabridge-run general --sync "$HOME/Downloads/Setup.exe"
yabridgectl status
```

Rescan the [wrapper directories](../yabridge.md#first-sync) in your DAW. Review [activation and cleanup](../yabridge.md#activation-and-cleanup) before enabling pruning. All DAWs using the same wrappers share the effects of a sync.
