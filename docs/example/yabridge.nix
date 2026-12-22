{config, ...}: {
  programs.yabridge = {
    enable = true;
    variant = "git";

    # Wine is already installed separately for this user.
    wine.install = false;

    # Use an existing prefix and inherit the five standard plugin directories.
    prefixes.general.path = "${config.home.homeDirectory}/.wine-audio";

    sync = {
      enable = true;
      # Review shared wrappers before opting into cleanup.
      prune = false;
      force = false;
    };
  };
}
