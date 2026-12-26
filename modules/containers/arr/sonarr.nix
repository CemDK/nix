{
  config,
  lib,
  ...
}:
let
  stack = "arr-stack";
  container = "sonarr";

  inherit (config) homelab;
  shared = config.homelab.containers;
  cfg = config.homelab.containers.${container};
in
{

  # ============================================================================
  # OPTIONS
  # ============================================================================
  options.homelab.containers.${container} = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable ${container} (requires ${stack} stack).";
    };
    url = lib.mkOption {
      type = lib.types.str;
      default = "${container}.${homelab.domain}";
    };
    configDir = lib.mkOption {
      type = lib.types.str;
      default = "${shared.${stack}.configDir}/${container}";
    };
  };

  # ============================================================================
  # CONFIG
  # ============================================================================
  config = lib.mkIf (shared.enable && shared.${stack}.enable && cfg.enable) {
    homelab.containers.${stack}.services.${container}.port = "8989";

    homelab.containers.requiredDirs = [
      { directory = "${cfg.configDir}/data/config"; }
    ];

    virtualisation.oci-containers.containers.${container} = {
      image = "lscr.io/linuxserver/sonarr:latest";
      pull = "newer";
      inherit (shared) environment;

      volumes = [
        "${cfg.configDir}/data/config:/config"
        "${shared.storagePath}:/data"
      ];
    }
    // shared.${stack}.wireguard.containerConfig;
  };
}
