{
  description = "Example declarative yabridge configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    yabridge-flake = {
      url = "github:9Prestidigitator/yabridge-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    home-manager,
    nixpkgs,
    yabridge-flake,
    ...
  }: {
    homeConfigurations.your-user = home-manager.lib.homeManagerConfiguration {
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      modules = [
        yabridge-flake.homeModules.default
        ./yabridge.nix
        {
          home = {
            username = "your-user";
            homeDirectory = "/home/your-user";
            stateVersion = "26.05";
          };
        }
      ];
    };
  };
}
