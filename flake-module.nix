{ inputs, self, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages = {
        open-browser-use = pkgs.callPackage ./open-browser-use.nix { src = inputs.open-browser-use; };
        browser = pkgs.callPackage ./package.nix { inherit (self'.packages) open-browser-use; };
        default = self'.packages.browser;
      };
    };

  flake.homeManagerModules.default =
    { lib, pkgs, ... }:
    {
      imports = [ ./hm-module.nix ];
      programs.open-browser-use.package =
        lib.mkDefault
          self.packages.${pkgs.stdenv.hostPlatform.system}.open-browser-use;
    };
}
