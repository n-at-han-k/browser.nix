{ inputs, ... }:
{
  perSystem =
    { pkgs, self', ... }:
    let
      # How both images start the browser. Extra chromium flags (e.g. --headless=new, a URL) go
      # after the image name. --no-sandbox: Docker's default seccomp blocks the user namespaces
      # Chromium's sandbox needs, and the store's suid helper can't be setuid.
      browserEntrypoint = [
        (pkgs.lib.getExe self'.packages.browser)
        "--ozone-platform=wayland"
        "--no-sandbox"
        "--disable-dev-shm-usage"
        "--ignore-certificate-errors"
        "--test-type"
        "--no-first-run"
        "--no-default-browser-check"
      ];

      fontsConf = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };

      # A full NixOS system beside the slim browser image below: boot.isContainer, the
      # browser and CLI as system packages, nothing else.
      nixosSystem = inputs.nixpkgs.lib.nixosSystem {
        system = pkgs.stdenv.hostPlatform.system;
        modules = [
          {
            boot.isContainer = true;
            environment.systemPackages = [
              self'.packages.browser
              self'.packages.open-browser-use-cli
            ];
            system.stateVersion = "26.05";
          }
        ];
      };
    in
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
            "FONTCONFIG_FILE=${fontsConf}"
          ];
          Entrypoint = browserEntrypoint;
        };
      };

      # The NixOS system above as a layered Docker image: its toplevel closure is the rootfs
      # (its /init would boot it, with --privileged for systemd). It runs the browser directly,
      # as any uid (--user): /tmp is writable by everyone and is the home, and the system's
      # tools are on PATH (/sw/bin), so compose needs no entrypoint, flags, PATH or tmpfs.
      packages.nixos = pkgs.dockerTools.buildLayeredImage {
        name = "browser.nix-layered";
        tag = "latest";
        contents = [
          nixosSystem.config.system.build.toplevel
          fontsConf
        ];
        fakeRootCommands = ''
          mkdir -p tmp
          chmod 1777 tmp
        '';
        config = {
          Env = [
            "PATH=/sw/bin"
            "HOME=/tmp"
            "FONTCONFIG_FILE=${fontsConf}"
          ];
          Entrypoint = browserEntrypoint;
        };
      };
    };
}
