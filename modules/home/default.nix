{
  config,
  pkgs,
  lib,
  ...
}:
let
  scripts = import ./scripts.nix { inherit pkgs; };

  link = config.lib.file.mkOutOfStoreSymlink;
  localFiles = "${config.home.homeDirectory}/.config/nix/dotfiles";
  configs = {
    alacritty = "${localFiles}/alacritty";
    hypr = "${localFiles}/hypr";
    lazygit = "${localFiles}/lazygit";
    mango = "${localFiles}/mango";
    neovide = "${localFiles}/neovide";
    rex = "${localFiles}/rex";
    rofi = "${localFiles}/rofi";
    tmux = "${localFiles}/tmux";
    waybar = "${localFiles}/waybar";
    wallpapers = "${localFiles}/wallpapers";
    xkb = "${localFiles}/xkb";
  };
  claudeSkills = lib.mapAttrs' (
    name: _:
    lib.nameValuePair ".claude/skills/${name}" { source = link "${localFiles}/claude/skills/${name}"; }
  ) (lib.filterAttrs (_: type: type == "directory") (builtins.readDir ../../dotfiles/claude/skills));
  cstack = "${config.home.homeDirectory}/dev/personal/cstack/skills";
  cstackSkills = lib.listToAttrs (
    map (name: lib.nameValuePair ".claude/skills/${name}" { source = link "${cstack}/${name}"; }) [
      "bespoke"
      "commit-batches"
    ]
  );
in
{
  imports = [
    ./options.nix
    ./fzf
    ./nvim
    ./zsh
    { home.file = claudeSkills; }
    { home.file = cstackSkills; }
  ];

  home = {
    packages =
      with pkgs;
      [
        # ---------------------------------
        # Packages managed by home-manager
        # ---------------------------------
        # eza
        # fzf
        # gh
        # zsh
        # ---------------------------------

        #diffing tools
        delta
        diff-so-fancy
        ydiff
        difftastic

        alacritty
        bat
        btop
        unstable.ccusage
        chafa # draws images in Rex panes (claude-image-viewer)
        curl
        fd
        git
        gnumake
        htop
        jq
        lazygit
        localsend
        nh
        neovide
        neovim
        # obsidian
        ripgrep
        starship
        statix
        tldr
        tmux
        unzip
        vim
        wget

      ]
      ++ builtins.attrValues scripts
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        # Linux-only packages
        # anki # using brew for macos
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        flock
      ];

    sessionVariables = {
      NH_FLAKE = "${config.home.homeDirectory}/.config/nix";
    };
  };

  xdg = {
    enable = true;
    cacheHome = "${config.home.homeDirectory}/.cache";
    configHome = "${config.home.homeDirectory}/.config";
    dataHome = "${config.home.homeDirectory}/.local/share";
    stateHome = "${config.home.homeDirectory}/.local/state";
  };

  xdg.configFile =
    builtins.mapAttrs (_name: config: {
      source = link "${config}";
      recursive = true;
    }) configs
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      "direnv/direnvrc".text = ''
        source ${pkgs.nix-direnv}/share/nix-direnv/direnvrc
      '';
    };

  home.file = {
    ".local/scripts" = {
      source = ../../dotfiles/scripts;
      recursive = true;
    };
    ".local/share/claude-sounds" = {
      source = ../../dotfiles/assets/sounds;
      recursive = true;
    };
  };

  home.file.".claude/settings.json".source = link "${localFiles}/claude/settings.json";
  home.file.".claude/statusline.sh".source = link "${localFiles}/claude/statusline.sh";
  home.file.".claude/output-styles".source = link "${localFiles}/claude/output-styles";

  home.file.".local/bin/rex" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    source = link "${config.home.homeDirectory}/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex";
  };

  home.activation.generateSshKey = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -f "$HOME/.ssh/id_ed25519" ]; then
      mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
      ${pkgs.openssh}/bin/ssh-keygen -t ed25519 -f "$HOME/.ssh/id_ed25519" -N "" -C "$USER@$(${pkgs.hostname}/bin/hostname)"
    fi
  '';

  # ============================================================================
  # EXTRA PROGRAMS
  # ============================================================================
  programs = {
    home-manager.enable = true;

    git = {
      enable = true;
      signing.format = null;
      lfs = {
        enable = true;
      };
      settings = {
        user = {
          name = "CemDK";
          email = "25245902+CemDK@users.noreply.github.com";
        };
        init.defaultBranch = "main";
        core.editor = "vim";
        core.autocrlf = "input";
        # commit.gpgsign = true;
        push = {
          default = "simple";
          followTags = true;
          autoSetupRemote = true;
        };
        pull.rebase = true;
        rebase.autoStash = true;
      };
      ignores = [
        "**/.claude/settings.local.json"
        ".DS_Store"
        ".direnv"
        ".env*"
        ".envrc"
        "zHide" # I have neo-tree rules to hide clutter under this file
      ];
    };

    gh = {
      enable = true;
      gitCredentialHelper = {
        enable = true;
      };
    };

    eza = {
      enable = true;
      git = true;
      extraOptions = [
        "--group-directories-first"
        "--header"
      ];
    };

    direnv = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      enable = true;
      enableZshIntegration = true;
      nix-direnv.enable = true;
    };
  };

  # ============================================================================
  # NIX GENERATION CLEANUP
  # ============================================================================
  # The nix.gc timer in common.nix handles nix-collect-garbage, but doesn't
  # expire home-manager generations or nix profile history. This timer covers
  # those two so old generations don't keep the store bloated.
  systemd.user.services.nix-generation-cleanup = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "Expire old Nix and home-manager generations";
    Service = {
      Type = "oneshot";
      ExecStart = toString (
        pkgs.writeShellScript "nix-generation-cleanup" ''
          MIN_KEEP=5

          # Expire home-manager generations older than 30 days, but always keep $MIN_KEEP
          total=$(${pkgs.home-manager}/bin/home-manager generations | ${pkgs.coreutils}/bin/wc -l)
          if [ "$total" -gt "$MIN_KEEP" ]; then
            ${pkgs.home-manager}/bin/home-manager expire-generations "-30 days" 2>/dev/null || true
          fi

          # Wipe old nix profile history, keeping at least $MIN_KEEP
          total=$(${pkgs.nix}/bin/nix profile history 2>/dev/null | ${pkgs.gnugrep}/bin/grep -c "^Version" || echo "0")
          if [ "$total" -gt "$MIN_KEEP" ]; then
            ${pkgs.nix}/bin/nix profile wipe-history --older-than 30d 2>/dev/null || true
          fi
        ''
      );
    };
  };

  systemd.user.timers.nix-generation-cleanup = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "Expire old Nix and home-manager generations";
    Timer = {
      OnCalendar = "weekly";
      Persistent = true;
    };
    Install.WantedBy = [ "timers.target" ];
  };

  # gtk.gtk4.theme = null;
}
