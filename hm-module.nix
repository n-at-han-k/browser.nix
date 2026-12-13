# Installs the browser (Chromium + open-browser-use extension and native host) and the
# open-browser-use CLI.
{ config, lib, ... }:
let
  cfg = config.programs.browser;
in
{
  options.programs.browser = {
    enable = lib.mkEnableOption "Chromium with open-browser-use";
    package = lib.mkOption {
      type = lib.types.package;
      description = "The browser package.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [
      cfg.package
      cfg.package.open-browser-use-cli
    ];
  };
}
