{
  config,
  lib,
  self,
  ...
}:
{
  # ============================================================================
  # IMPORTS
  # ============================================================================
  imports = [
    "${self}/hosts/common.nix"
    ./packages.nix
    ./sops.nix
    "${self}/modules/home"
    "${self}/modules/features/wakatime"
  ];

  dev.enable = true;

  # ============================================================================
  # HOST IDENTITY
  # ============================================================================
  common = {
    user = "cem";
    home = "/home/cem";
  };

  # ============================================================================
  # SERVICES
  # ============================================================================
  # “When I run home-manager switch, ask systemd --user to
  # start/stop/restart services using systemd-native logic,
  # instead of manually killing and restarting them.”
  systemd.user.startServices = "sd-switch";

  services.ssh-agent.enable = true;

  # ============================================================================
  # HOME SETTINGS
  # ============================================================================
  news.display = "show";

  home = {
    username = config.common.user;
    homeDirectory = config.common.home;
    stateVersion = "25.11";
    file =
      let
        win = path: { source = config.lib.file.mkOutOfStoreSymlink path; };
      in
      {
        ".local/bin/cmd.exe" = win "/mnt/c/Windows/System32/cmd.exe";
        ".local/bin/clip.exe" = win "/mnt/c/Windows/System32/clip.exe";
        ".local/bin/wsl.exe" = win "/mnt/c/Windows/System32/wsl.exe";
        ".local/bin/tasklist.exe" = win "/mnt/c/Windows/System32/tasklist.exe";
        ".local/bin/git.exe" = win "/mnt/c/Program Files/Git/cmd/git.exe";
        ".local/bin/tailscale" = win "/mnt/c/Program Files/Tailscale/tailscale.exe";
        ".local/bin/zed" = win "/mnt/c/Users/CemDe/AppData/Local/Programs/Zed/bin/zed";
        ".local/bin/explorer.exe" = win "/mnt/c/Windows/explorer.exe";
        ".local/bin/powershell.exe" = win "/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe";
        ".local/bin/pwsh.exe" = win "/mnt/c/Program Files/PowerShell/7/pwsh.exe";
        ".local/bin/winget.exe" = win "/mnt/c/Users/CemDe/AppData/Local/Microsoft/WindowsApps/winget.exe";
        ".local/bin/code" = win "/mnt/c/Users/CemDe/AppData/Local/Programs/Microsoft VS Code/bin/code";
        ".local/bin/neovide.exe" = win "/mnt/c/Program Files/Neovide/neovide.exe";
        ".local/bin/win32yank.exe" = win "/mnt/c/Program Files/Neovim/bin/win32yank.exe";
      };
  };

  targets.genericLinux.enable = true;
}
