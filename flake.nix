{
  description = "uomoe: unofficial utility app for The University of Manchester";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (pkgs: rec {
        uomoe-bin = pkgs.callPackage ./nix/package.nix { };
        default = uomoe-bin;
      });

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.default}/bin/uomoe";
        };
      });

      overlays.default = final: _prev: {
        uomoe-bin = final.callPackage ./nix/package.nix { };
      };

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
