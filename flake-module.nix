{ inputs, self, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages.browser = pkgs.callPackage ./package.nix { src = inputs.open-browser-use; };
      packages.open-browser-use = self'.packages.browser.open-browser-use;
      packages.open-browser-use-cli = self'.packages.browser.open-browser-use-cli;

      packages.default = pkgs.dockerTools.buildImage {
        name = "browser";
        tag = "latest";
        copyToRoot = [
          self'.packages.browser
          self'.packages.open-browser-use-cli
          pkgs.bash
          pkgs.coreutils
          pkgs.dejavu_fonts
          pkgs.dockerTools.fakeNss
        ];
        extraCommands = "mkdir -m 1777 tmp";
        config = {
          Env = [ "HOME=/tmp" ];
          Cmd = [ (pkgs.lib.getExe self'.packages.browser) ];
        };
      };
    };

  flake.homeManagerModules.default =
    { lib, pkgs, ... }:
    {
      imports = [ ./hm-module.nix ];
      programs.open-browser-use.package =
        lib.mkDefault
          self.packages.${pkgs.stdenv.hostPlatform.system}.open-browser-use-cli;
    };
}
