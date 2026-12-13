{ inputs, ... }:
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
          Env = [
            "HOME=/tmp"
            "FONTCONFIG_FILE=${pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; }}"
          ];
          Cmd = [ (pkgs.lib.getExe self'.packages.browser) ];
        };
      };
    };
}
