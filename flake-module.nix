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

      fontsConf = pkgs.makeFontsConf {
        fontDirectories = [
          pkgs.dejavu_fonts
          pkgs.nerd-fonts.comic-shanns-mono
          pkgs.nerd-fonts.jetbrains-mono
          # Colour emoji: without it every emoji (in pages and in xterm.js) draws as a box.
          pkgs.noto-fonts-color-emoji
        ];
      };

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
              self'.packages.click-to-component
            ];
            system.stateVersion = "26.05";
          }
        ];
      };
    in
    {
      packages.browser = pkgs.callPackage ./package.nix {
        src = inputs.open-browser-use;
        clickToComponent =
          inputs.click-to-component.packages.${pkgs.stdenv.hostPlatform.system}.extension-unpacked;
      };
      packages.open-browser-use = self'.packages.browser.open-browser-use;
      packages.react-devtools = self'.packages.browser.react-devtools;
      packages.open-browser-use-cli = self'.packages.browser.open-browser-use-cli;
      packages.click-to-component = self'.packages.browser.clickToComponent;

      packages.default = pkgs.dockerTools.buildLayeredImage {
        name = "browser";
        tag = "latest";
        contents = [
          self'.packages.browser
          self'.packages.open-browser-use-cli
          self'.packages.click-to-component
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
      # as any uid (--user <uid>:<gid>), the rootless-container pattern:
      #   - /etc/passwd and /etc/group are real files, writable by everyone, and the entrypoint
      #     adds the uid it runs as (the system is never activated, so NixOS's own users never
      #     reach /etc). Tools that look the user up (nix) need the entry.
      #   - HOME is /tmp, writable by everyone.
      #   - The Nix store and its database are writable by everyone, so nix works single-user,
      #     without a daemon, for whichever uid runs it.
      # The system's tools are on PATH (/sw/bin), so compose needs no entrypoint, flags or PATH.
      packages.nixos =
        let
          shell = "/sw/bin/bash";
          # Registers the running uid in /etc/passwd (and its gid in /etc/group) when it isn't
          # there, then starts the browser.
          addUser = pkgs.writeShellScript "add-user" ''
            uid=$(/sw/bin/id -u)
            gid=$(/sw/bin/id -g)
            if ! /sw/bin/getent passwd "$uid" >/dev/null; then
              echo "user:x:$uid:$gid::$HOME:${shell}" >> /etc/passwd
            fi
            if ! /sw/bin/getent group "$gid" >/dev/null; then
              echo "user:x:$gid:" >> /etc/group
            fi
            exec "$@"
          '';
        in
        pkgs.dockerTools.buildLayeredImage {
          name = "browser.nix-layered";
          tag = "latest";
          contents = [ nixosSystem.config.system.build.toplevel ];
          # Registers the image's store paths, so nix knows what the store already holds.
          includeNixDB = true;
          # The toplevel's etc is a link into the store (read-only, and never activated): the
          # container gets its own /etc, with passwd and group writable by everyone.
          fakeRootCommands = ''
            rm -f etc
            mkdir -p tmp etc nix/store nix/var/nix
            chmod 1777 tmp
            printf 'root:x:0:0::/root:${shell}\n' > etc/passwd
            printf 'root:x:0:\n' > etc/group
            printf 'passwd: files\ngroup: files\nhosts: files dns\n' > etc/nsswitch.conf
            # fontsConf includes /etc/fonts/conf.d: fontconfig's standard rules (without them every
            # family, sans-serif included, falls to whatever font sorts first), plus ComicShannsMono
            # as the preferred font for every generic family, so it is the browser's UI font too.
            mkdir -p etc/fonts/conf.d
            cp -L ${pkgs.fontconfig.out}/etc/fonts/conf.d/*.conf etc/fonts/conf.d/
            cat > etc/fonts/conf.d/50-comic-shanns-mono.conf <<'EOF'
            <?xml version="1.0"?>
            <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
            <fontconfig>
              <alias binding="strong"><family>sans-serif</family><prefer><family>ComicShannsMono Nerd Font</family></prefer></alias>
              <alias binding="strong"><family>serif</family><prefer><family>ComicShannsMono Nerd Font</family></prefer></alias>
              <alias binding="strong"><family>system-ui</family><prefer><family>ComicShannsMono Nerd Font</family></prefer></alias>
              <alias binding="strong"><family>monospace</family><prefer><family>ComicShannsMono Nerd Font Mono</family></prefer></alias>
            </fontconfig>
            EOF
            # NixOS makes /bin/sh (environment.binsh) and /usr/bin/env (environment.usrbinenv) when
            # it activates, which this image never does: linked here instead, with /bin/bash beside
            # them (as ~/infra/clan's shared/bin-shells.nix), so scripts hardcoding those paths run
            # (pnpm's node_modules/.bin shims are `#!/bin/sh`). Into /sw/bin, the system's own tools.
            mkdir -p bin usr/bin
            ln -sfn /sw/bin/sh bin/sh
            ln -sfn /sw/bin/bash bin/bash
            ln -sfn /sw/bin/env usr/bin/env
            chmod 0666 etc/passwd etc/group
            chmod 1777 nix/store
            chmod -R a+rwX nix/var
            # nix sets permissions on its per-user dirs on every start, which only their owner
            # can: left out, they are created by whichever uid runs nix first.
            rm -rf nix/var/nix/profiles/per-user nix/var/nix/gcroots/per-user
            # nix sets permissions on its per-user dirs on every start, which only their owner
            # can: left out, they are created by whichever uid runs nix first.
            rm -rf nix/var/nix/profiles/per-user nix/var/nix/gcroots/per-user
          '';
          config = {
            Env = [
              "PATH=/sw/bin"
              "HOME=/tmp"
              "FONTCONFIG_FILE=${fontsConf}"
              # No /etc/ssl: nix's downloads use this bundle.
              "NIX_SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt"
              # Single-user nix in a container: no build users, no sandbox (Docker blocks the
              # namespaces it needs), flakes on.
              "NIX_CONFIG=experimental-features = nix-command flakes\nsandbox = false\nbuild-users-group ="
            ];
            Entrypoint = [ "${addUser}" ] ++ browserEntrypoint;
          };
        };
    };
}
