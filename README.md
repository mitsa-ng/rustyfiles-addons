# rustyfiles add-ons: MangoDisk and DSH

Two add-ons for [rustyfiles](https://github.com/gelenmedya/rustyfiles) that open as tabs of its
main window:

- **MangoDisk**: [harry0703/MangoDisk](https://github.com/harry0703/MangoDisk) (disk clean-up,
  duplicates, large files, uninstalling), built with a serve mode so its interface is shown in
  the tab, in rustyfiles' colours.
- **DSH**: [deepseek-ai/deepseek-harness](https://github.com/deepseek-ai/deepseek-harness), an
  agent that works on files, with the Node.js it needs in the same folder.

Both follow upstream by themselves. `.github/workflows/update.yml` looks twice an hour for a
new MangoDisk release or a new `@deepseek-ai/dsh` on npm, builds the add-on, attaches it to a
release here and lists it in `addons.json`. rustyfiles reads that list (each add-on's
`addon.json` names it under `update`), checks the download's SHA-256 and uses the new version
the next time the add-on's tab is opened.

## What it needs

rustyfiles with add-on tabs: `rustyfiles-addon-tabs.patch`, against
[gelenmedya/rustyfiles](https://github.com/gelenmedya/rustyfiles) at the commit in
`host/upstream`. Builds of it for macOS, Windows and Linux are in the releases named
`rustyfiles-<commit>-r<n>` (not signed). `.github/workflows/host.yml` builds Windows and Linux,
starts each with a demo add-on in a tab and checks the page is on screen.

On Linux an add-on's page is shown in its tab under X11, or XWayland on a Wayland desktop;
run natively on Wayland, the tab offers to open the page in the browser instead.

## Installing one

Make a folder named after the add-on in
`~/Library/Application Support/rustyfiles/addons/` and put its `addon.json` in it
(`mangodisk/addon.json` or `dsh/addon.json` from this repository). rustyfiles downloads the rest.

## How an add-on works

An add-on is a program of its own, never code loaded into rustyfiles. rustyfiles starts it
with `--serve --theme <system|light|dark|black> --lang <code>` in the folder the tab was
opened from; it serves its page on 127.0.0.1, prints the page's address on stdout and ends
when its stdin closes. A `tab.css` beside the program is put into the page by rustyfiles,
with the theme in `<html data-host-theme>`: that is how DSH takes rustyfiles' colours.

## Building here

```
mangodisk/build.sh 3.0.1-r1      # needs Rust, pnpm, Node.js
dsh/build.sh 0.3.0-rc.4-r1
./make-addon.sh mangodisk/payload   # installs it on this Mac
```

The version is upstream's, then `-r` and the number in `<add-on>/revision`; raise that number
when the add-on's own files change.

## Licences

MangoDisk is GPL-3.0-only: `mangodisk/serve.patch` is under the same licence, and each
MangoDisk release here carries the complete source it was built from. dsh and Node.js are
MIT. The scripts of this repository are MIT.
