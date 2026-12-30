# source this file; nothing is added to shell profiles
# All tools, caches and build results live in one folder. Set DESKINVOLVE_TOOLS to move it (no spaces).
export DESKINVOLVE_TOOLS=${DESKINVOLVE_TOOLS:-$HOME/deskinvolve-toolchain}
T=$DESKINVOLVE_TOOLS
export RUSTUP_HOME=$T/rustup CARGO_HOME=$T/cargo PUB_CACHE=$T/pub-cache VCPKG_ROOT=$T/vcpkg
export VCPKG_DISABLE_METRICS=1 VCPKG_MAX_CONCURRENCY=${VCPKG_MAX_CONCURRENCY:-6} CARGO_BUILD_JOBS=${CARGO_BUILD_JOBS:-6} VCPKG_DEFAULT_BINARY_CACHE=$T/vcpkg-cache
export FLUTTER_SUPPRESS_ANALYTICS=true DART_SUPPRESS_ANALYTICS=true
export PATH=$T/cargo/bin:$T/flutter/bin:$T/bin:$PATH
