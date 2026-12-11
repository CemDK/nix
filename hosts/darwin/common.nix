{
  config,
  pkgs,
  lib,
  self,
  ...
}:
let
  inherit (config.common) user home host;
in
{

  # ============================================================================
  # IMPORTS
  # ============================================================================
  imports = [
    "${self}/hosts/common.nix"
    "${self}/modules/features/stylix"
  ];

  # ============================================================================
  # NIX CONFIGURATION
  # ============================================================================
  nix = {
    enable = true;

    # Daily instead of weekly: a week of `nix develop` runs in a flake repo once filled the store with 44 GB of
    # source copies. launchd runs a missed time after the Mac wakes.
    gc.interval = [
      {
        Hour = 3;
        Minute = 15;
      }
    ];

    # A build that finds less than 20 GB free collects garbage until 50 GB are free.
    settings = {
      min-free = 20 * 1024 * 1024 * 1024;
      max-free = 50 * 1024 * 1024 * 1024;
    };
  };

  # ============================================================================
  # USER MANAGEMENT
  # ============================================================================
  users.users.${user} = {
    home = "${home}";
    openssh.authorizedKeys.keys = config.common.sshKeys;
  };

  # ============================================================================
  # NETWORKING
  # ============================================================================
  networking.hostName = lib.mkDefault host;

  # ============================================================================
  # SERVICES
  # ============================================================================
  # nix-darwin's openssh module has no typed `settings` option like NixOS, so
  # the directives are rendered into extraConfig from an attrset here.
  services.openssh = {
    enable = true;
    extraConfig =
      let
        sshdSettings = {
          AllowUsers = user;
          KbdInteractiveAuthentication = "no";
          LogLevel = "VERBOSE";
          MaxAuthTries = 5;
          PasswordAuthentication = "no";
          PermitRootLogin = "no";
        };
      in
      lib.concatLines (lib.mapAttrsToList (k: v: "${k} ${toString v}") sshdSettings);
  };

  # ============================================================================
  # ENVIRONMENT
  # ============================================================================
  environment = {
    shells = [
      pkgs.bash
      pkgs.zsh
    ];

    variables = {
      HOMEBREW_NO_ANALYTICS = "1";
      HOMEBREW_NO_ENV_HINTS = "1";
    };

    # nix-darwin's tailscale module always installs /etc/resolver/ts.net as a link into
    # /etc/static. tailscaled (1.104+) refuses to write through that link and reports
    # "openat ts.net: path escapes from parent" in `tailscale status`. Let tailscaled
    # own the file; it writes the same `nameserver 100.100.100.100`.
    etc."resolver/ts.net".enable = lib.mkIf config.services.tailscale.enable (lib.mkForce false);
  };

  # ============================================================================
  # KEYBOARD
  # Declarative keyboard layout (US with z/y swapped for QWERTZ muscle memory)
  keylayout = {
    enable = true;
    name = "U.S. Custom";
    baseLayout = "us";
    swapKeys = {
      y = "z";
      z = "y";
    };
    optionOverrides = {
      a = {
        lower = "ä";
        upper = "Ä";
      };
      o = {
        lower = "ö";
        upper = "Ö";
      };
      u = {
        lower = "ü";
        upper = "Ü";
      };
      d = {
        lower = "ö";
        upper = "Ö";
      };
      f = {
        lower = "ü";
        upper = "Ü";
      };
    };
    inherit user;
    inherit home;
  };

  # Anne Pro 2 (PC layout): swap Left Alt <-> Left Cmd so the key next to space is Cmd,
  # like Alt as mainMod on Linux. Right Alt stays Option for the umlauts. Caps -> Escape.
  # Same key System Settings > Keyboard > Modifier Keys writes; applied on (re)connect.
  system.activationScripts.postActivation.text =
    let
      device = "1241-41619-0"; # VendorID 0x04d9, ProductID 0xa293
      remap =
        src: dst:
        "<dict><key>HIDKeyboardModifierMappingSrc</key><integer>${toString src}</integer><key>HIDKeyboardModifierMappingDst</key><integer>${toString dst}</integer></dict>";
      capsLock = 30064771129; # 0x700000039
      escape = 30064771113; # 0x700000029
      leftAlt = 30064771298; # 0x7000000E2
      leftCmd = 30064771299; # 0x7000000E3
    in
    ''
      echo "configuring Anne Pro 2 modifier keys..." >&2
      sudo -u ${user} defaults -currentHost write -g com.apple.keyboard.modifiermapping.${device} -array \
        '${remap leftAlt leftCmd}' '${remap leftCmd leftAlt}' '${remap capsLock escape}'

      # Apply defaults (symbolic hotkeys etc.) without logging out
      echo "activating settings..." >&2
      sudo -u ${user} /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
    '';

  # ============================================================================
  # SYSTEM
  # ============================================================================
  system = {
    primaryUser = user;
    configurationRevision = self.rev or self.dirtyRev or null;

    startup.chime = false;

    defaults = {
      LaunchServices.LSQuarantine = false; # quarantine downloaded apps?
      loginwindow.GuestEnabled = false;

      # ============================================================================
      # DOCK
      # ============================================================================
      dock = {
        autohide = true;
        autohide-delay = 0.0;
        autohide-time-modifier = 0.2;
        expose-animation-duration = 0.2;
        launchanim = false;
        mouse-over-hilite-stack = true;
        mru-spaces = false;
        persistent-apps = [
          "/Applications/Zen.app"
          "${pkgs.alacritty}/Applications/Alacritty.app"
          "/Applications/Anki.app"
          # "${pkgs.obsidian}/Applications/Obsidian.app"
          "/System/Applications/System Settings.app"
        ];
        persistent-others = [
          {
            folder = {
              path = "/Applications/";
              displayas = "folder";
            };
          }

          {
            folder = {
              path = "${home}/Downloads/";
              displayas = "folder";
            };
          }
        ];
        show-recents = false;
      };

      # ============================================================================
      # FINDER
      # ============================================================================
      finder = {
        AppleShowAllExtensions = true;
        AppleShowAllFiles = false;
        CreateDesktop = false;
        FXDefaultSearchScope = "SCcf"; # current folder
        FXEnableExtensionChangeWarning = false;
        FXPreferredViewStyle = "Nlsv";
        QuitMenuItem = true;
        ShowExternalHardDrivesOnDesktop = false;
        ShowHardDrivesOnDesktop = false;
        ShowPathbar = true;
        ShowStatusBar = false;
        _FXShowPosixPathInTitle = true;
        _FXSortFoldersFirst = true;
      };

      # ============================================================================
      # TRACKPAD
      # ============================================================================
      trackpad = {
        Clicking = true;
        TrackpadThreeFingerDrag = true;
        TrackpadThreeFingerTapGesture = 2;
      };

      # ============================================================================
      # NSGLOBALDOMAIN
      # ============================================================================
      NSGlobalDomain = {
        AppleInterfaceStyle = "Dark";
        ApplePressAndHoldEnabled = false;
        AppleShowAllExtensions = true;
        AppleShowAllFiles = true;
        AppleSpacesSwitchOnActivate = false;
        InitialKeyRepeat = 14;
        KeyRepeat = 2;
        NSAutomaticSpellingCorrectionEnabled = false;
        NSWindowResizeTime = 0.0;
      };

      WindowManager = {
        StandardHideWidgets = true;
      };

      controlcenter.BatteryShowPercentage = true;
      controlcenter.NowPlaying = true;

      # ============================================================================
      # OTHER PREFERENCES
      # ============================================================================
      CustomUserPreferences = {
        "com.microsoft.VSCode" = {
          ApplePressAndHoldEnabled = false;
        };

        # Natural Scroll (swipescrolldirection) messes up scrollwheel direction...
        # set it to false on non macbooks
        NSGlobalDomain."com.apple.mouse.linear" = true;
        NSGlobalDomain."com.apple.swipescrolldirection" = lib.mkDefault true;

        "com.apple.desktopservices" = {
          # Avoid creating .DS_Store files on network or USB volumes
          DSDontWriteNetworkStores = true;
          DSDontWriteUSBStores = true;
        };

        "com.apple.AdLib" = {
          allowApplePersonalizedAdvertising = false;
        };

        "com.apple.symbolichotkeys" = {
          AppleSymbolicHotKeys = {
            "60".enabled = false; # Disable input source switching (Ctrl+Space) for zsh autosuggestion-accept
            "61".enabled = false; # Disable input source switching (Ctrl+Option+Space)
            "64".enabled = false; # Disable Spotlight search (Cmd+Space) for Raycast
            # Cmd+Shift+<n> belongs to AeroSpace (move-node-to-workspace)
            "28".enabled = false; # Disable screenshot of screen to file (Cmd+Shift+3)
            "29".enabled = false; # Disable screenshot of screen to clipboard (Ctrl+Cmd+Shift+3)
            "30".enabled = false; # Disable screenshot of selected area to file (Cmd+Shift+4)
            "31".enabled = false; # Disable screenshot of selected area to clipboard (Ctrl+Cmd+Shift+4)
            # Screenshot & recording toolbar: Cmd+Shift+5 -> Option+Shift+V
            "184" = {
              enabled = true;
              value = {
                # ascii 'v', keycode 9, shift+option (131072+524288)
                parameters = [
                  118
                  9
                  655360
                ];
                type = "standard";
              };
            };
          };
        };

        "com.raycast.macos" = {
          raycastGlobalHotkey = "Command-49"; # Cmd+Space
          raycastPreferredWindowMode = "compact";
          raycastShouldFollowSystemAppearance = true;
          showFavoritesInCompactMode = true;
        };
      };
    };
  };
}
