{
  config,
  inputs,
  lib,
  pkgs,
  self,
  ...
}:
let
  inherit (config.common) user;
in
{

  # ============================================================================
  # IMPORTS
  # ============================================================================
  imports = [
    "${self}/hosts/nixos/common.nix"
    "${self}/modules/profiles/desktop"
    ./hardware-configuration.nix
    "${self}/modules/features/stylix"
    "${self}/modules/features/hyprland"
    "${self}/modules/features/mango"
    "${self}/modules/features/sddm"
    "${self}/modules/features/steam"
    "${self}/modules/features/libvirt"
    "${self}/modules/profiles/laptop/power-management.nix"

    # Hardware Support: WiFi, GPU, microphone, trackpoint, touchpad
    # Power Efficiency: AMD P-State driver, TLP/power-profiles integration, SSD TRIM
    # Proper Drivers: AMD microcode, GPU acceleration, modern modesetting
    # Bug Fixes: Touchpad clicking, backlight control, sleep/suspend
    # Performance: Early KMS, hardware acceleration, CPU frequency scaling
    # Automatic Kernel Updates: Ensures minimum kernel versions for hardware support
    inputs.nixos-hardware.nixosModules.lenovo-thinkpad-t14-amd-gen2
  ];

  # ============================================================================
  # HOST IDENTITY
  # ============================================================================
  common = {
    user = "cemdk";
    home = "/home/cemdk";
    sshKeys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMkxY16Fqr2xYCl3t3v+K63gP4YDblxU1to736/QwISu cemdk@Cems-MacBook-Pro"
    ];
  };

  # ============================================================================
  # USER
  # ============================================================================
  users.motd = "There is no motd ;)";

  # The gtksourceview theme patches the library itself, so gtksourceview and
  # everything using it (virt-manager) compile locally on every nixpkgs bump.
  # Not in modules/features/stylix: stylix has no such target on nix-darwin.
  stylix.targets.gtksourceview.enable = false;

  # Synaptics 06cb:00bd reader. Enroll with `fprintd-enroll`.
  # fprintd turns on fingerprint auth for every PAM service (sudo, sddm, polkit, ...)
  services.fprintd.enable = true;

  # ============================================================================
  # SERVICES
  # ============================================================================
  services = {
    displayManager.autoLogin = {
      enable = true;
      inherit user;
    };
    flatpak.enable = true;
    # tailscaled starts at boot; the login from `tailscale up` persists in /var/lib/tailscale
    tailscale.enable = true;
    gvfs.enable = true;
    udisks2.enable = true;
    dbus.enable = true;

    # set the kernel trigger for the mic LED to none
    # and make it user-writable, so micmute-led below can control the LED
    udev.extraRules = lib.concatStringsSep ", " [
      ''ACTION=="add", SUBSYSTEM=="leds", KERNEL=="platform::micmute"''
      ''ATTR{trigger}="none"''
      ''RUN+="${pkgs.coreutils}/bin/chmod 666 /sys/class/leds/platform::micmute/brightness"''
    ];
  };

  # LED on = mic listening, LED off = mic off
  systemd.user.services.micmute-led = {
    description = "Sync thinkpad mic LED state with actual mic state";
    wantedBy = [ "default.target" ];
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = 2;
    };
    script = ''
      led=/sys/class/leds/platform::micmute/brightness
      sync_led() {
        if ${pkgs.wireplumber}/bin/wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null | ${pkgs.gnugrep}/bin/grep -q MUTED; then
          echo 0 > "$led"
        else
          echo 1 > "$led"
        fi
      }
      sync_led
      ${pkgs.pulseaudio}/bin/pactl subscribe | ${pkgs.gnugrep}/bin/grep --line-buffered -E "on (source|server)" | while read -r _; do
        sync_led
      done
    '';
  };

  # flatpak turns on fonts.fontDir, which bakes a font path into xwayland and
  # forces a local xwayland build. Nothing here uses X core fonts, so keep the cached one.
  programs.xwayland.defaultFontPath = lib.mkForce "";

  # ============================================================================
  # NETWORKING & FIREWALL
  # ============================================================================
  networking.firewall.allowedTCPPorts = [
    53317 # localsend port
    8081 # expo go
  ];

  # ============================================================================
  # BOOTLOADER
  # ============================================================================
  # boot.loader.grub.device = "/dev/vda";
  # boot.loader.grub.enable = true;
  # boot.loader.grub.useOSProber = true;
  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
    timeout = 1; # hold Space at boot to show the menu
  };

  # Nothing on this laptop needs the network before login
  systemd.services.NetworkManager-wait-online.enable = false;

  # ============================================================================
  # HARDWARE
  # ============================================================================
  hardware = {
    bluetooth.enable = true;
    uinput.enable = true;
    graphics = {
      enable = true;
      enable32Bit = true;
    };
  };
  # input.touchpad.disable_while_typing = false;

  # Hibernation target: the 7.5G swap partition is too small for a 28G RAM image.
  # systemd picks the highest-priority swap for hibernation and stores its location
  # (incl. file offset) in an EFI variable, which the systemd initrd uses to resume,
  # so no resume=/resume_offset= kernel params are needed.
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 32 * 1024; # MiB
      priority = 10;
    }
  ];

  # ============================================================================
  # SYSTEM
  # ============================================================================
  system.stateVersion = "25.05";
}
