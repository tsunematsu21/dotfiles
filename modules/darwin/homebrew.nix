{ inputs, ... }:

{
  flake.modules.darwin.homebrew = { hostConfig, ... }: {
    imports = [ inputs.nix-homebrew.darwinModules.nix-homebrew ];

    nix-homebrew = {
      enable = true;
      user = hostConfig.username;
      enableRosetta = false;
      autoMigrate = true;
    };

    homebrew = {
      enable = true;
      user = hostConfig.username;
      onActivation = {
        autoUpdate = false;
        cleanup = "none";
        upgrade = false;
      };
      taps = [ "BarutSRB/tap" ];
      brews = [ "leaf-md" ];
      casks = [
        # keep-sorted start
        "affinity"
        "barutsrb/tap/omniwm"
        "chatgpt"
        "codexbar"
        "discord"
        "font-hackgen-nerd"
        "ghostty"
        "google-chrome"
        "linear"
        "notion"
        "obsidian"
        "slack"
        "tuna"
        "visual-studio-code"
        "zen"
        # keep-sorted end
      ];
    };
  };
}
