# The Linux build of rustyfiles (crates/rf-app) with add-on tabs, for building and trying it
# on a machine that is not Linux: the libraries GPUI and the web view need, a virtual
# screen and a software Vulkan to look at the result.
FROM rust:1-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential pkg-config libxcb1-dev libxkbcommon-dev libxkbcommon-x11-dev \
    libfreetype-dev libfontconfig1-dev libwebkit2gtk-4.1-dev libgtk-3-dev \
    xvfb xauth x11-apps imagemagick mesa-vulkan-drivers libvulkan1 dbus-x11 fonts-dejavu-core xdotool procps python3-minimal sway grim wayland-utils zip \
    && rm -rf /var/lib/apt/lists/*
ENV CARGO_TARGET_DIR=/target
WORKDIR /src
