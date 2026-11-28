{ pkgs, ... }:
{

  # ============================================================================
  # PACKAGES
  # ============================================================================
  # INFO: everything in /hosts/linux is managed via home-manager
  # so we only add packages to home.packages
  # neither environment.systemPackages = ...
  # nor users.users.<username>.packages = ...
  # are used for generic linux systems

  # Add home-manager packages here
  # This installs into $HOME/.nix-profile
  home.packages = with pkgs; [
    # Development tools
    minio-client
    redis
    stripe-cli
    # dioxus-cli
    ngrok
    bun
    pastel
    unstable.opencode
    unstable.codex
    sops
    # Git related
    lazygit
    delta
    diff-so-fancy
    ydiff
    difftastic

    # Sandboxing related
    socat
    bubblewrap

    # Stuff
    # miktex
    (texliveMedium.withPackages (
      ps: with ps; [
        latexmk
        llncs
        tocbibind
        datetime
        fmtcount
        enumitem
      ]
    ))
    texlab
    zathura
    conda
    fastfetch
    google-cloud-sdk
    iperf3
    mkvtoolnix-cli
    unstable.spotdl
    unstable.deno
    unstable.yt-dlp

    # TODO: look into making this work nicely
    # use this to mount a remote filesystem on my VPS via SSH
    fuse
    sshfs

    chromium
    uv
    esphome

    google-chrome
    unstable.pmbootstrap

  ];

}
