#!/bin/sh

set -eu

case "$(uname -s)" in
  Darwin) ;;
  *)
    echo "Unsupported operating system: $(uname -s)" >&2
    exit 1
    ;;
esac

if ! xcode-select -p >/dev/null 2>&1; then
  echo "Xcode Command Line Tools are required; opening the installer."
  xcode-select --install
  echo "Complete the installation, then run this script again."
  exit 1
fi

host_name="${DOTFILES_HOSTNAME:-$(hostname -s)}"

if [ -x /nix/nix-installer ]; then
  echo "Nix is already installed; skipping nix-installer."
elif [ -x /nix/var/nix/profiles/default/bin/nix ]; then
  echo "Nix is already installed, but not by nix-installer." >&2
  exit 1
else
  curl -sSfL https://artifacts.nixos.org/nix-installer | \
    sh -s -- install --enable-flakes \
      --extra-conf 'trusted-users = root masato.tsunematsu'
fi

. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh

if [ -d "$HOME/dotfiles/.git" ]; then
  echo "Using existing repository at $HOME/dotfiles"
elif [ -e "$HOME/dotfiles" ]; then
  echo "$HOME/dotfiles exists but is not a Git repository." >&2
  exit 1
elif xcode-select -p >/dev/null 2>&1 && command -v git >/dev/null 2>&1; then
  git clone https://github.com/tsunematsu21/dotfiles.git "$HOME/dotfiles"
else
  nix shell nixpkgs#git -c \
    git clone https://github.com/tsunematsu21/dotfiles.git "$HOME/dotfiles"
fi

cd "$HOME/dotfiles"

available_hosts="$(
  /nix/var/nix/profiles/default/bin/nix eval --raw --no-update-lock-file \
    "$HOME/dotfiles#darwinConfigurations" \
    --apply 'attrs: builtins.concatStringsSep " " (builtins.attrNames attrs)'
)"

case " $available_hosts " in
  *" $host_name "*) ;;
  *)
    echo "Unknown host configuration: $host_name" >&2
    echo "Available host configurations: $available_hosts" >&2
    exit 1
    ;;
esac

# Use the same locked nix-darwin for the bootstrap CLI and the system configuration.
sudo /nix/var/nix/profiles/default/bin/nix run --no-update-lock-file \
  "$HOME/dotfiles#darwinConfigurations.$host_name.config.system.build.darwin-rebuild" -- \
  switch --no-update-lock-file --flake "$HOME/dotfiles#$host_name"

echo "Installation complete. Refresh the shell with:"
echo "  exec -l \"\$SHELL\""
