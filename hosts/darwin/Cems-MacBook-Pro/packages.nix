{
  config,
  pkgs,
  ...
}:
let
  inherit (config.common) user;
in
{

  # ============================================================================
  # FONTS
  # ============================================================================
  fonts.packages = [ pkgs.nerd-fonts.meslo-lg ];

  # ============================================================================
  # SYSTEM PACKAGES
  # ============================================================================
  # this installs into /nix/store/...
  environment.systemPackages = with pkgs; [
    aerospace
    hidden-bar
    mkalias
    nodejs
    raycast
    stats
    # claude-code
  ];

  # Add user packages here
  # This installs into $HOME/.nix-profile
  users.users.${user}.packages = with pkgs; [
    wakatime-cli
    # (google-cloud-sdk.withExtraComponents [ google-cloud-sdk.components.gke-gcloud-auth-plugin ])
    # cloudfoundry-cli
    # gotools
    # k9s
    # kubectl
    # kubernetes-helm
    # kubevela
    #
    # minikube
    # postman
    # yarn
    #
    # go
    # opentofu
    # podman
    # podman-desktop
    # terragrunt
    nix-search-tv
    fastfetch
    # opencode
    uv # blender-mcp server runs via uvx

    redis

    # Linux workloads: colima's VM (vz with Rosetta, so amd64 images build fast, e.g. enne-platform's deploy.sh)
    # and the docker CLI with buildx and compose
    colima
    docker-client
  ];

  # Add home-manager managed packages here
  # This installs into $HOME/.nix-profile
  # home.packages = with pkgs; [
  #   # bat
  # ];

  services.aerospace = {
    enable = true;
    package = pkgs.aerospace;
    settings = fromTOML (builtins.readFile ../../../dotfiles/aerospace/aerospace.toml);
  };

  # ============================================================================
  # OTHER CONFIGURATIONS
  # ============================================================================

}
