{
  config,
  self,
  secrets,
  pkgs,
  ...
}:
let
  inherit (config.common) user;
  cfg = config.homelab.containers;

  container = name: import "${self}/modules/containers/${name}";
in
{

  # ============================================================================
  # IMPORTS
  # ============================================================================
  imports = [
    "${self}/hosts/nixos/common.nix"
    ./hardware-configuration.nix

    "${self}/modules/backup.nix"

    # Homelab profile (options + server baseline)
    "${self}/modules/profiles/homelab"

    # Container options and modules
    "${self}/modules/containers/options.nix"
    (container "adguardhome")
    (container "arr")
    (container "audiobookshelf")
    (container "calibre-web")
    (container "homer")
    (container "it-tools")
    (container "mealie")
    (container "navidrome")
    (container "traefik")
  ];

  # ============================================================================
  # HOST IDENTITY
  # ============================================================================
  common = {
    user = "cemdk";
    home = "/home/cemdk";
    sshKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMkxY16Fqr2xYCl3t3v+K63gP4YDblxU1to736/QwISu cemdk@Cems-MacBook-Pro"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEK9NI+GOni/O6aZ1yj/JQVAhOJ5YiGRGK+K/y5MTpGp cemdk@mac-mini"
    ];
  };

  # ============================================================================
  # ENVIRONMENT
  # ============================================================================
  # environment.variables = {
  #   KEY = "VALUE";
  # };

  # ============================================================================
  # HOMELAB
  # ============================================================================
  homelab = {
    domain = "cemdk.net";

    containers = {
      enable = false;
      configPath = "/home/${user}/.config/nix/modules/containers";
      storagePath = "/mnt/storage/data";

      arr-stack = {
        enable = true;
        configDir = "/home/${user}/.config/nix/modules/containers/arr";
      };
      adguardhome.enable = true;
      audiobookshelf.enable = true;
      calibre-web.enable = true;
      homer.enable = true;
      it-tools.enable = true;
      mealie.enable = true;
      navidrome.enable = true;
      traefik.enable = true;
    };
  };

  # ============================================================================
  # FILESYSTEMS
  # ============================================================================
  # TODO: look into disko and use it instead?
  fileSystems."/mnt/storage" = {
    device = "/dev/disk/by-uuid/362EAAD12EAA8A07";
    fsType = "ntfs-3g";
    options = [
      "nofail" # don't block boot if drive is missing
      "x-systemd.automount"
      "x-systemd.idle-timeout=600"
    ];
  };

  fileSystems."/mnt/backups/containers" = {
    device = "/dev/disk/by-uuid/024b126d-17fb-41e8-8652-b00ecc2da3c6";
    fsType = "ext4";
    options = [
      "nofail" # don't block boot if USB is unplugged
      "x-systemd.automount"
      "x-systemd.idle-timeout=600"
    ];
  };

  # ============================================================================
  # SERVICES
  # ============================================================================
  services = {
    samba-wsdd.enable = false;
    samba = {
      enable = false;
      openFirewall = true; # opens ports 139, 445
      settings = {
        global = {
          "workgroup" = "WORKGROUP";
          "server string" = "lab-phy-01";
          "security" = "user";
          "map to guest" = "Never";
          "hosts allow" = "127. 192.168.178.";
          "hosts deny" = "ALL";
        };
        data = {
          path = "${cfg.storagePath}";
          browseable = "yes";
          "read only" = "no";
          "valid users" = "${user}";
          "create mask" = "0644";
          "directory mask" = "0755";
        };
      };
    };
  };

  # Enable Podman socket so Traefik can discover containers
  systemd.sockets."podman".enable = true;

  systemd.services =
    (builtins.listToAttrs (
      map (name: {
        name = "podman-${name}";
        value = {
          after = [
            "ensure-container-dirs.service"
            "create-podman-network.service"
          ];
          requires = [ "create-podman-network.service" ];
        };
      }) cfg.networks.consumers
    ))
    // {
      create-podman-network = with config.virtualisation.oci-containers; {
        serviceConfig.Type = "oneshot";
        serviceConfig.RemainAfterExit = true;
        wantedBy = [ "multi-user.target" ];
        before = map (name: "${backend}-${name}.service") cfg.networks.consumers;
        script = ''
          # Create traefik_network
          ${pkgs.podman}/bin/podman network exists ${cfg.networks.traefik} || \
            ${pkgs.podman}/bin/podman network create --driver=bridge ${cfg.networks.traefik}
          # Create arr stack egress network
          ${pkgs.podman}/bin/podman network exists ${cfg.arr-stack.networks.egress.name} || \
            ${pkgs.podman}/bin/podman network create \
              --driver=bridge \
              --subnet ${cfg.arr-stack.networks.egress.subnet} \
              ${cfg.arr-stack.networks.egress.name}
          # Create arr stack internal media network
          ${pkgs.podman}/bin/podman network exists ${cfg.arr-stack.networks.media.name} || \
            ${pkgs.podman}/bin/podman network create \
              --driver=bridge \
              --internal \
              --subnet ${cfg.arr-stack.networks.media.subnet} \
              ${cfg.arr-stack.networks.media.name}
        '';
      };
    };

  # ============================================================================
  # NETWORKING & FIREWALL
  # ============================================================================
  networking.firewall.allowedTCPPorts = [
    80
    443
    53317 # localsend
  ];

  services.avahi = {
    enable = true;
    openFirewall = true;
    settings.publish = {
      disable-publishing = false;
      publish-addresses = true;
      publish-workstation = true;
    };
  };

  # ============================================================================
  # SECRETS (sops-nix)
  # ============================================================================
  sops = {
    defaultSopsFile = secrets + "/global.yaml";
    age = {
      sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
    };
  };

  # ============================================================================
  # BOOTLOADER
  # ============================================================================
  boot = {
    loader = {
      timeout = 1;
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
    };
    kernelParams = [ "i915.fastboot=1" ];
    initrd.kernelModules = [ "i915" ];
  };

  # ============================================================================
  # HARDWARE
  # ============================================================================
  hardware.bluetooth.enable = true;
  hardware.uinput.enable = true;

  # ============================================================================
  # SYSTEM
  # ============================================================================
  system.stateVersion = "25.05";
}
