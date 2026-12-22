{
  description = "Yabridge flake";

  inputs = {
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    yabridge = {
      url = "github:robbert-vdh/yabridge/master";
      flake = false;
    };
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.05";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
  };

  outputs = inputs @ {
    flake-parts,
    nixpkgs,
    ...
  }:
    flake-parts.lib.mkFlake {inherit inputs;} {
      systems = ["x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin"];
      perSystem = {system, ...}: let
        pkgs = import nixpkgs {
          inherit system;
          config.allowUnfree = true;
        };
        supported = system == "x86_64-linux";
        bridges = import ./packages/yabridge {
          inherit pkgs;
          source = inputs.yabridge;
        };
      in {
        packages = pkgs.lib.optionalAttrs supported (bridges // {default = bridges.yabridge-git;});
        devShells.default = pkgs.callPackage ./devshell.nix {};
        formatter = pkgs.alejandra;
        checks = pkgs.lib.optionalAttrs supported {
          yabridge-platforms = import ./tests/yabridge-platforms.nix {inherit pkgs inputs;};
          yabridge = import ./tests/yabridge.nix {inherit pkgs inputs;};
        };
      };

      flake.homeManagerModules = inputs.self.homeModules;
      flake.homeModules.default = inputs.self.homeModules.yabridge;
      flake.homeModules.yabridge = import ./modules/yabridge {
        source = inputs.yabridge;
        bridgePkgs = nixpkgs.legacyPackages.x86_64-linux;
      };
    };
}
