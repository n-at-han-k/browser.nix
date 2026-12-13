{ inputs, self, ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      packages.default = pkgs.callPackage ./package.nix { src = inputs.open-browser-use; };
    };

  flake.homeManagerModules.default =
    { lib, pkgs, ... }:
    {
      imports = [ ./hm-module.nix ];
      programs.open-browser-use.package =
        lib.mkDefault
          self.packages.${pkgs.stdenv.hostPlatform.system}.default.open-browser-use;
    };
}
