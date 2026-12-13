{
  inputs,
  lib,
  options,
  pkgs,
  ...
}:
{
  # ============================================================================
  # OPTIONS
  # ============================================================================
  options.common = {
    user = lib.mkOption {
      type = lib.types.str;
      description = "Primary user account name.";
    };
    host = lib.mkOption {
      type = lib.types.str;
      description = "Host name of the machine.";
    };
    home = lib.mkOption {
      type = lib.types.str;
      description = "Absolute path to the primary user's home directory.";
    };
    sshKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "SSH public keys authorized for the primary user.";
    };
  };

  # ============================================================================
  # CONFIGURATION
  # ============================================================================
  config = {
    common.sshKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICv2aYggpgL+gvqJZrAOcDbeFuoK28bExP6LLjoBj2J1 cem@Cem-Ryzen"
    ];

    nix = {
      nixPath = [
        "nixpkgs=${inputs.nixpkgs}"
      ];
      package = lib.mkIf (options.nix ? package) pkgs.nix;

      settings = {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        warn-dirty = false;
      };

      gc = {
        automatic = lib.mkDefault true;
        options = "--delete-older-than 30d";
      }
      // lib.optionalAttrs (!pkgs.stdenv.hostPlatform.isDarwin) {
        dates = "weekly";
      };
    };

    nixpkgs.config.allowUnfree = true;
  };
}
