{ inputs, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    {
      packages.browser = pkgs.callPackage ./package.nix { src = inputs.open-browser-use; };
      packages.open-browser-use = self'.packages.browser.open-browser-use;
      packages.open-browser-use-cli = self'.packages.browser.open-browser-use-cli;

      packages.default = pkgs.dockerTools.buildLayeredImage {
        name = "browser";
        tag = "latest";
        contents = [
          self'.packages.browser
          self'.packages.open-browser-use-cli
          pkgs.bash
          pkgs.coreutils
          pkgs.dejavu_fonts
          (pkgs.dockerTools.fakeNss.override {
            extraPasswdLines = [ "browser:x:1000:1000:browser:/home/browser:/bin/bash" ];
            extraGroupLines = [ "browser:x:1000:" ];
          })
        ];
        # The default user is `browser` (1000); `--user <uid>:<gid>` runs it as anyone
        # else, so the home is writable by every user, like /tmp.
        fakeRootCommands = ''
          mkdir -p home/browser tmp
          chown 1000:1000 home/browser
          chmod 1777 home/browser tmp
        '';
        config = {
          User = "browser";
          WorkingDir = "/home/browser";
          Env = [
            "HOME=/home/browser"
            "FONTCONFIG_FILE=${pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; }}"
          ];
          # Extra chromium flags (e.g. --headless=new, a URL) go after the image name.
          # --no-sandbox: Docker's default seccomp blocks the user namespaces Chromium's
          # sandbox needs, and the store's suid helper can't be setuid.
          Entrypoint = [
            (pkgs.lib.getExe self'.packages.browser)
            "--ozone-platform=wayland"
            "--no-sandbox"
            "--disable-dev-shm-usage"
            "--ignore-certificate-errors"
            "--test-type"
            "--no-first-run"
            "--no-default-browser-check"
          ];
        };
      };
    };
}
