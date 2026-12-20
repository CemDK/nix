{ config, pkgs, ... }:
let
  # mango ignores unknown keywords at runtime and the exit code of `mango -p`
  # is unreliable, so grep its output; fails nixos-rebuild before switching.
  configCheck = pkgs.runCommand "mango-config-check" { } ''
    export HOME=$TMPDIR/home
    mkdir -p $HOME/.config
    cp -r ${../../../dotfiles/mango} $HOME/.config/mango
    cp -r ${../../../dotfiles/xkb} $HOME/.config/xkb
    chmod -R u+w $HOME/.config
    log=$(${config.programs.mango.package}/bin/mango -p 2>&1 | sed 's/\x1b\[[0-9;]*m//g' || true)
    if grep -q 'ERROR' <<<"$log"; then
      echo "$log"
      echo "dotfiles/mango has errors for mango ${config.programs.mango.package.version}"
      exit 1
    fi
    touch $out
  '';
in
{
  imports = [ ../wayland-desktop ];

  # use newer mango from unstable nixpkgs
  programs.mango = {
    enable = true;
    package = pkgs.unstable.mango;
  };

  system.checks = [ configCheck ];

  environment.systemPackages = with pkgs; [
    swaybg # for the wallpaper
    wlr-randr # Monitor info / modes
  ];
}
