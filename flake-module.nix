{ inputs, self, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages.default = pkgs.callPackage ./package.nix { src = inputs.open-browser-use; };
      packages.open-browser-use = self'.packages.default.open-browser-use;

      packages.docker = pkgs.dockerTools.buildImage {
        name = "browser";
        tag = "latest";
        copyToRoot = [
          self'.packages.default
          self'.packages.open-browser-use
          pkgs.bash
          pkgs.coreutils
          pkgs.dejavu_fonts
          pkgs.dockerTools.fakeNss
        ];
        extraCommands = "mkdir -m 1777 tmp";
        config = {
          Env = [ "HOME=/tmp" ];
          Cmd = [ (pkgs.lib.getExe self'.packages.default) ];
        };
      };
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
