#!/usr/bin/env bash
set -euo pipefail

# Installs prerequisites for building and testing codex-rs on Ubuntu.
# - System deps: build tools, pkg-config, OpenSSL headers, ripgrep, curl, git, just (if available)
# - Rust toolchain via rustup (>= 1.81)
# - Rust components: rustfmt, clippy
# - cargo-insta for snapshot tests

echo "[1/6] Updating apt package lists"
export DEBIAN_FRONTEND=noninteractive
sudo apt-get update -y

echo "[2/6] Installing system packages"
sudo apt-get install -y \
  build-essential pkg-config libssl-dev \
  ripgrep curl git ca-certificates \
  just || true

# Ensure CA certificates are up to date
sudo update-ca-certificates || true

echo "[3/6] Installing rustup (if missing)"
if ! command -v rustup >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
fi

# Ensure cargo/rustup are on PATH for this shell
if [ -f "$HOME/.cargo/env" ]; then
  # shellcheck disable=SC1090
  source "$HOME/.cargo/env"
fi
export PATH="$HOME/.cargo/bin:$PATH"

echo "[4/6] Installing Rust toolchain 1.81.0 + components"
rustup toolchain install 1.81.0 --profile minimal
rustup default 1.81.0
rustup component add rustfmt clippy --toolchain 1.81.0

echo "[5/6] Installing cargo-insta and just (if needed)"
# cargo-insta requires a recent rustc; we now have it via rustup
cargo install cargo-insta || true

# If just binary not available from apt, install via cargo
if ! command -v just >/dev/null 2>&1; then
  cargo install just || true
fi

echo "[6/6] Versions"
set +e
echo -n "ripgrep: "; rg --version | head -n1 || true
echo -n "just:    "; just --version || true
echo -n "rustc:   "; rustc --version || true
echo -n "cargo:   "; cargo --version || true
echo -n "insta:   "; cargo insta --version || true
set -e

echo "All prerequisites attempted. If any step shows 'not found', re-run the script after checking network/apt." 

