# Chromium on its own profile, with open-browser-use installed from the Web Store
# (External Extensions) and its Go native host registered (NativeMessagingHosts).
# Chrome starts the host with the extension origin as its argument; it serves the
# SDK socket in /tmp/open-browser-use.
#
# clickToComponent (the unpacked Click to Component extension, if given) is
# loaded on every launch via --load-extension: hover a React component and jump
# to its source in the editor.
{
  lib,
  buildGoModule,
  writeShellApplication,
  writeText,
  chromium,
  bubblewrap,
  src,
  extensionId ? "bgjoihaepiejlfjinojjfgokghnodnhd",
  clickToComponent ? null,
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

  loadExtension =
    lib.optionalString (clickToComponent != null) "--load-extension=${clickToComponent}";
in
writeShellApplication {
  name = "browser";
  runtimeInputs = [ chromium bubblewrap ];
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

    chrome=(chromium --user-data-dir="$profile" "''${scheme[@]}" ${loadExtension} "$@")

    # On a host desktop (NixOS), Chromium reads system policies from /etc that
    # force-install the user's system extensions into every profile, even
    # --user-data-dir. Mask those policy dirs in a bwrap namespace when they
    # exist. In the Docker image they don't (and bwrap can't unshare), so it
    # runs Chromium directly, like before.
    shopt -s nullglob
    policies=(/etc/chromium/policies/managed/*.json /etc/opt/chrome/policies/managed/*.json)
    if [ "''${#policies[@]}" -gt 0 ] && bwrap --ro-bind / / /bin/sh -c true >/dev/null 2>&1; then
      bwrap_args=(
        --ro-bind / /
        --dev-bind /dev /dev
        --proc /proc
        --bind /tmp /tmp
        --bind /run /run
        --bind "$profile" "$profile"
      )
      [ -d /etc/chromium/policies ] && bwrap_args+=(--tmpfs /etc/chromium/policies)
      [ -d /etc/opt/chrome/policies ] && bwrap_args+=(--tmpfs /etc/opt/chrome/policies)
      exec bwrap "''${bwrap_args[@]}" "''${chrome[@]}"
    fi
    exec "''${chrome[@]}"
  '';
  passthru = { inherit open-browser-use open-browser-use-cli hostManifest; }
    // lib.optionalAttrs (clickToComponent != null) { inherit clickToComponent; };
}
