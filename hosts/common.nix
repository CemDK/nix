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
      "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQDTgQK2vF0UiGGGTs2jZFTG2JdfMQgeshmnABQXXFzgvWjdoR0ev5nfnM6CXTSeNKCuxE/P0B3xth4nX4aSANvshWNTfhuR7BBjjMK0TrGVg6OW0ihIoju544NQ1YXcbMRIxGLZ7wXCKhsgdXQ9xACBcDmqz/zMJoSjWflncZ2dCxTbCJfvy888dGpnW+xI+zdcwG2ntUVYrpl9m2zJu5VVg+CEweQOzCUQ3l2s+agTbiQTNaImkLBTw7l58iEUSkMcRvhGKi7LnyvdAX1/nro4xoLu+jYb/+aBEtLbsvzDlAzlSTscTNXcReOqn+A+MjgwJWzzvG/WqgGWja0AoOLJ3ZbZk542nF6FL5d1cvyApFebBfLesOmWXkaD3OXBLeprpQlU4Dt8j7h1hgUmvK31diGXeg6eforstP7s+b56I22TsT5buVs6FqSBKkp/E2vOX1nJuyEVFt9mR1v2a5dzKC/wgjnI35Oscy7pQJapSehCopnvOD0Yx30LuVTmdPc= cem@Cem-Ryzen"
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
