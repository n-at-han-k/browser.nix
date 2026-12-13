# Chromium on its own profile, with open-browser-use installed from the Web Store
# (External Extensions) and its Go native host registered (NativeMessagingHosts).
# Chrome starts the host with the extension origin as its argument; it serves the
# SDK socket in /tmp/open-browser-use.
{
  lib,
  buildGoModule,
  writeShellApplication,
  writeText,
  chromium,
  src,
  extensionId ? "bgjoihaepiejlfjinojjfgokghnodnhd",
}:
let
  hostName = "com.ifuryst.open_browser_use.extension";

  open-browser-use-cli = buildGoModule {
    pname = "open-browser-use-cli";
    version = "0-unstable-97ca258";
    inherit src;
    subPackages = [ "cmd/open-browser-use" ];
    vendorHash = "sha256-ZpEFBaovKaOJMAgMiPljs0S9EsXwJ7ijn8x8hKUD7QI=";
    meta.mainProgram = "open-browser-use";
  };

  hostManifest = writeText "${hostName}.json" (
    builtins.toJSON {
      name = hostName;
      description = "open-browser-use native host";
      type = "stdio";
      path = lib.getExe open-browser-use-cli;
      allowed_origins = [ "chrome-extension://${extensionId}/" ];
    }
  );

  open-browser-use = writeText "${extensionId}.json" (
    builtins.toJSON { external_update_url = "https://clients2.google.com/service/update2/crx"; }
  );
in
writeShellApplication {
  name = "browser";
  runtimeInputs = [ chromium ];
  text = ''
    profile="''${BROWSER_PROFILE:-''${XDG_STATE_HOME:-$HOME/.local/state}/browser.nix}"
    mkdir -p "$profile/NativeMessagingHosts" "$profile/External Extensions"
    ln -sfn ${hostManifest} "$profile/NativeMessagingHosts/${hostName}.json"
    ln -sfn ${open-browser-use} "$profile/External Extensions/${extensionId}.json"

    # COLOR_SCHEME=dark (default) or light: the browser's own UI and what pages see
    # as prefers-color-scheme. Light is Chromium's default when it has no desktop
    # theme to follow, as in the container.
    scheme=()
    case "''${COLOR_SCHEME:-dark}" in
      dark) scheme=(--force-dark-mode) ;;
      light) ;;
      *) echo "COLOR_SCHEME must be dark or light, not '$COLOR_SCHEME'" >&2; exit 64 ;;
    esac

    exec chromium --user-data-dir="$profile" "''${scheme[@]}" "$@"
  '';
  passthru = { inherit open-browser-use open-browser-use-cli hostManifest; };
}
