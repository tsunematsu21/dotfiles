_:

{
  flake.modules.homeManager.activation =
    {
      config,
      hostConfig,
      pkgs,
      lib,
      ...
    }:
    {
      home.activation.preparePrivateDirectories =
        lib.hm.dag.entryBetween [ "linkGeneration" ] [ "writeBoundary" ]
          ''
            run ${pkgs.coreutils}/bin/install -d -m 700 \
              "${config.home.homeDirectory}/.aws" \
              "${config.home.homeDirectory}/.ssh" \
              "${config.xdg.configHome}/herdr"
          '';

      home.activation.installTunaScripts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${pkgs.coreutils}/bin/install -d -m 755 \
          "${config.home.homeDirectory}/Library/Scripts"
        run ${pkgs.coreutils}/bin/rm -f \
          "${config.home.homeDirectory}/Library/Scripts/append-obsidian-daily-note"
        run ${pkgs.coreutils}/bin/install -m 755 \
          "${hostConfig.dotfilesDirectory}/config/tuna/scripts/append-obsidian-daily-note" \
          "${config.home.homeDirectory}/Library/Scripts/append-obsidian-daily-note"
      '';

      home.activation.setupSafeChainAndMise = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${config.home.path}/bin/safe-chain setup-ci
        export PATH="$HOME/.safe-chain/shims:${pkgs.mise}/bin:$PATH"
        run ${pkgs.mise}/bin/mise install
      '';

      home.activation.installLefthook = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ -d "${hostConfig.dotfilesDirectory}/.git" ]; then
          (
            cd "${hostConfig.dotfilesDirectory}"
            export PATH="${pkgs.git}/bin:$PATH"
            # check-install can miss manually deleted hooks.
            hooks_dir="$(${pkgs.git}/bin/git rev-parse --git-path hooks)"
            if ! ${pkgs.lefthook}/bin/lefthook check-install ||
              [ ! -x "$hooks_dir/pre-commit" ] ||
              [ ! -x "$hooks_dir/pre-push" ]; then
              run ${pkgs.lefthook}/bin/lefthook install --force --reset-hooks-path
            fi
          )
        fi
      '';
    };
}
