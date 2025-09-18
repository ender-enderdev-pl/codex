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

echo "[3/7] Installing rustup (if missing)"
if ! command -v rustup >/dev/null 2>&1; then
  curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
fi

# Ensure cargo/rustup are on PATH for this shell
if [ -f "$HOME/.cargo/env" ]; then
  # shellcheck disable=SC1090
  source "$HOME/.cargo/env"
fi
export PATH="$HOME/.cargo/bin:$PATH"

echo "[4/7] Resolving required Rust toolchain"
# Prefer repo-pinned toolchain if present, else use TOOLCHAIN env, else fallback.
TOOLCHAIN_DEFAULT="1.89.0"
if [ -f "codex-rs/rust-toolchain.toml" ]; then
  # Extract channel value, e.g., 1.89.0
  PINNED=$(sed -n 's/^channel\s*=\s*"\(.*\)"/\1/p' codex-rs/rust-toolchain.toml | head -n1 || true)
  if [ -n "${PINNED:-}" ]; then
    TOOLCHAIN="$PINNED"
  fi
fi
TOOLCHAIN="${TOOLCHAIN:-${TOOLCHAIN_DEFAULT}}"
echo "Using Rust toolchain: ${TOOLCHAIN}"

echo "[5/7] Installing Rust toolchain + components"
rustup toolchain install "${TOOLCHAIN}" --profile minimal
rustup default "${TOOLCHAIN}"
rustup component add rustfmt clippy --toolchain "${TOOLCHAIN}"

echo "[6/7] Installing cargo-insta and just (if needed)"
# cargo-insta requires a recent rustc; we now have it via rustup
cargo install cargo-insta || true

# If just binary not available from apt, install via cargo
if ! command -v just >/dev/null 2>&1; then
  cargo install just || true
fi

echo "[7/7] Versions"
set +e
echo -n "ripgrep: "; rg --version | head -n1 || true
echo -n "just:    "; just --version || true
echo -n "rustc:   "; rustc --version || true
echo -n "cargo:   "; cargo --version || true
echo -n "insta:   "; cargo insta --version || true
set -e

echo "All prerequisites attempted. If any step shows 'not found', re-run the script after checking network/apt." 

# Detect PATH/conflicts and suggest/fix
if command -v cargo >/dev/null 2>&1; then
  CARGO_PATH=$(command -v cargo)
  case "$CARGO_PATH" in
    /usr/*)
      echo "Warning: system cargo detected at $CARGO_PATH (may be old)."
      echo "Attempting to remove distro rustc/cargo to avoid conflicts..."
      sudo apt-get remove -y rustc cargo || true
      ;;
  esac
fi

# Ensure rustup cargo is earlier on PATH in future shells
if ! grep -q "\.cargo/bin" "$HOME/.profile" 2>/dev/null && ! grep -q "\.cargo/bin" "$HOME/.bashrc" 2>/dev/null; then
  echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> "$HOME/.profile"
  echo 'export PATH="$HOME/.cargo/bin:$PATH"' >> "$HOME/.bashrc"
  echo "Added ~/.cargo/bin to PATH in ~/.profile and ~/.bashrc. Open a new shell or: source ~/.profile"
fi
