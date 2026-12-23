{config, ...}: let
  home = config.home.homeDirectory;
  effects = "${home}/.wine-effects";
in {
  programs.yabridge = {
    enable = true;

    # Other builds: "stable", "experimental" and "ara".
    variant = "git";
    # Optional fixes for master-based builds, applied before local patches.
    # pullRequests = [544];
    # extraPatches = [./my-fix.patch];

    # Keep the selected Wine available internally without adding it to PATH
    # in the user profile. Set install = true if you want Wine there too.
    wine.install = false;

    # Named prefixes replace the default ~/.wine registration.
    prefixes = {
      # Inherit all five standard plugin directories.
      general.path = "${home}/.wine-audio";

      effects = {
        path = effects;
        # To provision this prefix during activation, enable both lines.
        # initialize = true;
        # winetricks = ["corefonts" "vcrun2022"];

        # This list replaces the defaults. Relative paths start at the prefix.
        pluginPaths = [
          "drive_c/Audio/VST2"
          "drive_c/Program Files/Common Files/VST3"
          "drive_c/Program Files/Common Files/CLAP"
        ];
      };
    };

    # Keep directories and exclusions added manually with yabridgectl.
    managePluginPathsExclusively = false;
    ctl = {
      # Leave existing CLI preferences alone. Uncomment to set them explicitly.
      # path = "auto";
      # vst2Location = "centralized";
      # noVerify = false;
      blacklist = [
        "${effects}/drive_c/Audio/VST2/Archived"
        "${effects}/drive_c/Audio/VST2/Acme Helper.dll"
      ];
      manageBlacklistExclusively = false;
    };

    runner = {
      enable = true;
      desktop.enable = true;
      winetricks.enable = true;
      # Inherit sync.enable. Set autoSync = false to sync only on request
      # after installations while keeping activation sync enabled.
    };

    sync = {
      enable = true;
      verify = false; # Avoid starting Wine for compatibility checks.
      verbose = false; # Set to true to see which plugins were skipped.
      force = false;
      prune = false; # Review leftovers across all prefixes before enabling.
    };

    # Replace these sample names with paths relative to each wrapper directory.
    # The first matching pattern wins. Only identical patterns merge settings.
    settings = {
      "Acme Analyzer*".group = "analyzers";
      "Acme*".group = "acme";
      "*".disable_pipes = false;
    };
    settingsOrder = ["Acme Analyzer*" "Acme*"];

    formats = {
      vst2.settings."Legacy*.so".group = "legacy";
      vst3 = {
        settings = {
          "Acme Analyzer*".editor_disable_host_scaling = true;
          "Acme Synth.vst3".group = "synth";
        };
        # Replace the shared order so the exact name precedes the vendor glob.
        settingsOrder = ["Acme Synth.vst3" "Acme Analyzer*" "Acme*"];
      };
      clap.settings."Acme*".group = "acme-clap";
    };
  };
}
