{
  config,
  lib,
  ...
}:
let
  container = "it-tools";

  inherit (config) homelab;
  shared = config.homelab.containers;
  cfg = config.homelab.containers.${container};

  helpers = import ../helpers.nix { inherit lib; };

  image = "ghcr.io/corentinth/it-tools:latest";
  port = "80";
in
{

  # ============================================================================
  # OPTIONS
  # ============================================================================
  options.homelab.containers.${container} = {
    enable = lib.mkEnableOption container;
    url = lib.mkOption {
      type = lib.types.str;
      default = "${container}.${homelab.domain}";
    };
  };

  # ============================================================================
  # CONFIG
  # ============================================================================
  config = lib.mkIf (shared.enable && cfg.enable) {
    homelab.containers.networks.consumers = [ container ];

    virtualisation.oci-containers.containers.${container} = {
      inherit image;
      pull = "newer";
      hostname = container;
      networks = [ shared.networks.traefik ];
      inherit (shared) environment;

      labels = helpers.mkTraefikLabels {
        name = container;
        inherit (cfg) url;
        inherit port;
      };
    };
  };
}
