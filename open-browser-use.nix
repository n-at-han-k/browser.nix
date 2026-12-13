# The open-browser-use Go binary. Started by Chrome with the extension origin as its argument,
# it runs as the native messaging host and serves the SDK socket in /tmp/open-browser-use.
{ buildGoModule, src }:
buildGoModule {
  pname = "open-browser-use";
  version = "0-unstable-97ca258";
  inherit src;
  subPackages = [ "cmd/open-browser-use" ];
  vendorHash = "sha256-ZpEFBaovKaOJMAgMiPljs0S9EsXwJ7ijn8x8hKUD7QI=";
  meta.mainProgram = "open-browser-use";
}
