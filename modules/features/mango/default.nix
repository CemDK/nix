{
  config,
  lib,
  pkgs,
  ...
}:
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

  # mango starts mango-session.target after importing WAYLAND_DISPLAY into
  # systemd and stops it on exit, so these follow the mango session only.
  mangoService = description: execStart: {
    inherit description;
    partOf = [ "mango-session.target" ];
    after = [ "mango-session.target" ];
    wantedBy = [ "mango-session.target" ];
    # Inherit the session PATH so waybar's on-click commands resolve
    environment.PATH = lib.mkForce null;
    serviceConfig = {
      ExecStart = execStart;
      Restart = "on-failure";
      RestartSec = 1;
    };
  };

  wlopm = "${pkgs.wlopm}/bin/wlopm";
in
{
  imports = [ ../wayland-desktop ];

  # use newer mango from unstable nixpkgs
  programs.mango = {
    enable = true;
    package = pkgs.unstable.mango;
  };

  system.checks = [ configCheck ];

  systemd.user.services = {
    mango-waybar = mangoService "Waybar (mango)" "${pkgs.waybar}/bin/waybar -c %h/.config/waybar/config-mango.jsonc";
    mango-swaybg = mangoService "Wallpaper (mango)" "${pkgs.swaybg}/bin/swaybg -m fill -i ${../../../dotfiles/wallpapers/oat/autumn-season-leafs-plant-scene-generative-ai.jpg}";
    mango-swayosd = mangoService "SwayOSD server (mango)" "${pkgs.swayosd}/bin/swayosd-server";
    mango-screen-off = mangoService "Screen off after 5 idle minutes (mango)" "${pkgs.swayidle}/bin/swayidle -w timeout 300 '${wlopm} --off \"*\"' resume '${wlopm} --on \"*\"'";
  };

  environment.systemPackages = with pkgs; [
    swaybg # for the wallpaper
    wlr-randr # Monitor info / modes
  ];
}
