# browser.nix

Chromium with the open-browser-use extension and CLI and the React Developer Tools
extension, as a Docker image.

## Install

```sh
docker pull ghcr.io/n-at-han-k/browser.nix:latest
```

Or build locally (loads as `browser:latest`):

```sh
docker load < $(nix build github:n-at-han-k/browser.nix --print-out-paths)
```

## Run

```sh
# on your Wayland desktop
docker run -d --name browser --user "$(id -u):$(id -g)" \
  -v $XDG_RUNTIME_DIR/$WAYLAND_DISPLAY:/tmp/$WAYLAND_DISPLAY \
  -e XDG_RUNTIME_DIR=/tmp -e WAYLAND_DISPLAY=$WAYLAND_DISPLAY \
  ghcr.io/n-at-han-k/browser.nix:latest

# or headless
docker run -d --name browser ghcr.io/n-at-han-k/browser.nix:latest --headless=new
```

It runs in dark mode. For light mode, add `-e COLOR_SCHEME=light`. The scheme applies
to the browser's own UI and is what pages see as `prefers-color-scheme`.

## Control

```sh
docker exec browser open-browser-use ping
docker exec browser open-browser-use open-tab --url https://example.com
docker exec browser open-browser-use tabs
docker exec browser open-browser-use navigate --tab-id <id> --url https://example.org
docker exec browser open-browser-use --help
```
