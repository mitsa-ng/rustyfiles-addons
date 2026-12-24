# Mangrove, and its add-ons MangoDisk and DSH

**Mangrove** is a file manager for macOS, Windows and Linux made from
[rustyfiles](https://github.com/gelenmedya/rustyfiles) (MIT), with two add-ons inside that open
as tabs of its main window:

- **MangoDisk**: [harry0703/MangoDisk](https://github.com/harry0703/MangoDisk) (disk clean-up,
  duplicates, large files, uninstalling), built with a serve mode so its interface is shown in
  the tab, in Mangrove's colours.
- **DSH**: [deepseek-ai/deepseek-harness](https://github.com/deepseek-ai/deepseek-harness), an
  agent that works on files. It is your own dsh, with your own settings in `~/.dsh`: nothing of
  dsh is bundled. With no dsh on the computer, the tab asks before installing it: with your npm
  (`npm install -g @deepseek-ai/dsh`), or with no Node.js, the current Node.js LTS from
  nodejs.org into `~/.local` first (winget's Node.js LTS on Windows).

Both add-ons come with the app and follow this repository by themselves:
`.github/workflows/update.yml` looks twice an hour for a new MangoDisk release, or a new
revision of an add-on here, builds it, attaches it to a release and lists it in `addons.json`.
Mangrove reads that list, checks the download's SHA-256 and uses the new version the next time
the add-on's tab is opened. rustyfiles with the add-on patch reads the same list.

## Mangrove itself

Mangrove is rustyfiles at the commit in `host/upstream`, with `rustyfiles-addon-tabs.patch`
(add-on tabs, the add-ons it comes with, the install question), renamed by `host/rebrand.sh`
with the logo in `host/brand/`. The source keeps rustyfiles' names, so upstream's changes still
apply. `.github/workflows/host.yml` builds it for Windows, Linux and macOS, starts the Windows
and Linux builds with a demo add-on in a tab and checks the page is on screen, runs the Mac's
self-test, and releases the programs as `mangrove-<commit>-r<n>` (not signed).

On Linux an add-on's page is shown in its tab under X11, or XWayland on a Wayland desktop;
run natively on Wayland, the tab offers to open the page in the browser instead.

## How an add-on works

An add-on is a program of its own, never code loaded into the app. The app starts it with
`--serve --theme <system|light|dark|black> --lang <code>` in the folder the tab was opened from;
it serves its page on 127.0.0.1, prints the page's address on stdout and ends when its stdin
closes. A program whose own tool is missing prints `needs-install: <what>` instead; the tab
asks, and on Install runs `<program> --install`, showing its output. A `tab.css` beside the
program is put into the page, with the theme in `<html data-host-theme>`: that is how DSH takes
the app's colours. An add-on the app comes with is put back from the app when its files go
missing, and cannot be removed.

## Building here

```
mangodisk/build.sh 3.0.2-r8          # needs Rust, pnpm, Node.js
dsh/build.sh user-r8
host/builtin.sh macos-arm64 builtin  # the add-ons the app comes with
host/rebrand.sh ../rustyfiles ../mangrove
MANGROVE_BUILTIN_ADDONS=$PWD/builtin ../mangrove/macos/build.sh release
```

MangoDisk's version is upstream's, then `-r` and the number in `mangodisk/revision`; DSH's is
`user-r` and the number in `dsh/revision`. Raise that number when the add-on's own files change.

## Licences

Mangrove keeps rustyfiles' MIT licence and notices. MangoDisk is GPL-3.0-only:
`mangodisk/serve.patch` is under the same licence, and each MangoDisk release here carries the
complete source it was built from. dsh and Node.js are MIT, and are installed from their own
publishers. The scripts and the Mangrove logo of this repository are MIT.
