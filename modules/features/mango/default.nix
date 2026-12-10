{ pkgs, ... }:
{
  imports = [ ../wayland-desktop ];

  # use newer mango from unstable nixpkgs
  programs.mango = {
    enable = true;
    package = pkgs.unstable.mango;
  };

  environment.systemPackages = with pkgs; [
    swaybg # for the wallpaper
    wlr-randr # Monitor info / modes
  ];
}
