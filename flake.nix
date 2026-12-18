{
  description = "Chromium with open-browser-use (Web Store extension + Go native host) and React Developer Tools";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts.url = "github:hercules-ci/flake-parts";
    open-browser-use = {
      url = "github:ifuryst/open-browser-use/97ca258065fc285991c46a65007d823de2996fd9";
      flake = false;
    };
    click-to-component = {
      url = "github:n-at-han-k/click-to-component-chrome-extension";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      imports = [ ./flake-module.nix ];
    };
}
