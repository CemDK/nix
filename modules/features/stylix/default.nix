_: {
  stylix = {
    enable = true;
    image = ../../../dotfiles/wallpapers/oat/autumn-season-leafs-plant-scene-generative-ai.jpg;

    polarity = "dark";

    # The gtksourceview theme patches the library itself, so gtksourceview and
    # everything using it (virt-manager) compile locally on every nixpkgs bump.
    targets.gtksourceview.enable = false;

    base16Scheme = {
      base00 = "#23272E";
      base01 = "#1e2227";
      base02 = "#2c313c";
      base03 = "#495162";
      base04 = "#6b717d";
      base05 = "#abb2bf";
      base06 = "#d7dae0";
      base07 = "#f8fafd";
      base08 = "#e45f69";
      base09 = "#d89250";
      base0A = "#e8b654";
      base0B = "#8fc66b";
      base0C = "#4cb5ca";
      base0D = "#55a7f5";
      base0E = "#cb5fe8";
      base0F = "#c4483f";
    };
  };
}
