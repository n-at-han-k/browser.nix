# Registers open-browser-use with the user's own Chromium-family browsers:
# the Web Store extension (External Extensions) and the Go native host (NativeMessagingHosts).
{ config, lib, ... }:
let
  cfg = config.programs.open-browser-use;
  hostName = "com.ifuryst.open_browser_use.extension";
in
{
  options.programs.open-browser-use = {
    enable = lib.mkEnableOption "open-browser-use native host and extension";
    package = lib.mkOption {
      type = lib.types.package;
      description = "The open-browser-use Go binary used as the native host.";
    };
    extensionId = lib.mkOption {
      type = lib.types.str;
      default = "bgjoihaepiejlfjinojjfgokghnodnhd";
    };
    browsers = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ "chromium" ];
      example = [
        "chromium"
        "google-chrome"
      ];
      description = "Browser config directories under ~/.config to register with.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
    xdg.configFile = lib.mkMerge (
      map (browser: {
        "${browser}/NativeMessagingHosts/${hostName}.json".text = builtins.toJSON {
          name = hostName;
          description = "open-browser-use native host";
          type = "stdio";
          path = lib.getExe cfg.package;
          allowed_origins = [ "chrome-extension://${cfg.extensionId}/" ];
        };
        "${browser}/External Extensions/${cfg.extensionId}.json".text = builtins.toJSON {
          external_update_url = "https://clients2.google.com/service/update2/crx";
        };
      }) cfg.browsers
    );
  };
}
