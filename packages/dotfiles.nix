{
  lib,
  neovim,
  nix,
  usage,
  writeTextFile,
  dotfilesDirectory,
  hostname,
}:

writeTextFile {
  name = "dotfiles";
  destination = "/bin/dotfiles";
  executable = true;

  text = ''
    #!${lib.getExe usage} bash
    #USAGE about "Manage the dotfiles configuration"
    #USAGE cmd "brew-check" help="List undeclared Homebrew package removal candidates without uninstalling"
    #USAGE cmd "diff" help="Build and compare the Nix system closure"
    #USAGE cmd "edit" help="Open the dotfiles directory in the editor"
    #USAGE cmd "rebuild" help="Apply the host configuration"
    #USAGE cmd "update" help="Update flake inputs and compare the Nix system closure"

    set -eu

    build_and_diff() {
      echo "Building the system configuration..."
      system="$(${lib.getExe nix} build --no-link --print-out-paths \
        "${dotfilesDirectory}#darwinConfigurations.${hostname}.system" "$@")"

      echo "Comparing with the current system..."
      closure_diff="$(${lib.getExe nix} store diff-closures /run/current-system "$system")"
      if [ -n "$closure_diff" ]; then
        printf '%s\n' "$closure_diff"
      else
        echo "No Nix closure changes."
      fi
    }

    case "$1" in
      brew-check)
        # Keep all files in one private directory and remove them on every exit.
        review_dir=$(mktemp -d) || exit 2
        trap 'rm -rf "$review_dir"' EXIT
        trap 'exit 2' HUP INT TERM
        if ! ${lib.getExe nix} eval --raw \
          "${dotfilesDirectory}#darwinConfigurations.${hostname}.config.homebrew.brewfile" > "$review_dir/Brewfile"; then
          echo "Error: could not evaluate the Homebrew configuration; comparison skipped." >&2
          exit 2
        fi

        status=0
        HOMEBREW_NO_AUTO_UPDATE=1 brew bundle cleanup \
          --file="$review_dir/Brewfile" --formula --cask </dev/null \
          > "$review_dir/output" 2> "$review_dir/errors" || status=$?

        if [ "$status" -eq 0 ]; then
          cat "$review_dir/errors" >&2
          echo "No undeclared Homebrew formulae or casks found."
        elif [ "$status" -eq 1 ] && [ ! -s "$review_dir/errors" ] &&
          awk '
            /^Would uninstall (formulae|casks):$/ { heading = 1; next }
            /^Run `brew bundle cleanup --force` to make these changes\.$/ { footer = 1; next }
            heading && !footer && /^[[:alnum:]@+_.\/ -]+$/ { candidate = 1; next }
            { invalid = 1 }
            END { exit !(candidate && footer && !invalid) }
          ' "$review_dir/output"; then
          sed '/^Run `brew bundle cleanup --force` to make these changes\.$/d' "$review_dir/output"
          echo "Review only: nothing was uninstalled. Keep any packages you still need."
          exit 1
        else
          cat "$review_dir/output" >&2
          cat "$review_dir/errors" >&2
          echo "Error: Homebrew comparison failed or returned an unrecognized result (status $status)." >&2
          exit 2
        fi
        ;;

      diff)
        shift
        cd "${dotfilesDirectory}"
        build_and_diff "$@"
        ;;

      edit)
        shift
        editor="''${EDITOR:-${lib.getExe neovim}}"
        exec "$editor" "${dotfilesDirectory}"
        ;;

      rebuild)
        shift
        exec sudo /run/current-system/sw/bin/darwin-rebuild switch --flake "${dotfilesDirectory}#${hostname}" "$@"
        ;;

      update)
        shift
        cd "${dotfilesDirectory}"
        ${lib.getExe nix} flake update
        build_and_diff "$@"
        ;;
    esac
  '';

  meta = {
    description = "Manage the dotfiles configuration";
    license = lib.licenses.mit;
    mainProgram = "dotfiles";
    platforms = lib.platforms.darwin;
  };
}
