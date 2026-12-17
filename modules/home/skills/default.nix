{
  config,
  pkgs,
  lib,
  ...
}:
let
  homeDir = config.home.homeDirectory;
  link = config.lib.file.mkOutOfStoreSymlink;
  agentsMd = "${homeDir}/.config/nix/dotfiles/agents/AGENTS.md";
  pstackModelsMd = "${homeDir}/.config/nix/dotfiles/claude/rules/pstack-models.md";

  stacks = {
    tstack = {
      repo = "https://github.com/t3dotgg/tstack.git";
      subdirs = [ "skills" ];
      exclude = [ "council" ]; # owned by cstack
    };

    cursor = {
      repo = "https://github.com/cursor/plugins.git";
      subdirs = [
        "harness/pstack/claude-code/skills"
        "harness/pstack/claude-code/docs/harness"
        "thermos/skills"
      ];
    };

    cstack = {
      path = "${homeDir}/dev/personal/cstack/skills";
      skills = [
        "bespoke"
        "commit-batches"
        "council"
        "orchestrate"
      ]
      ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
        "airdrop"
      ];
    };

    local = {
      path = "${homeDir}/.config/nix/dotfiles/claude/skills";
    };
  };

  skillsConfig = pkgs.writeText "agent-skills-config.json" (
    builtins.toJSON {
      inherit homeDir stacks;
      cacheDir = "${config.xdg.dataHome}/agent-skills";
      targets = [
        ".agents/skills" # agy, Codex, OpenCode, T3 Code
        ".claude/skills" # Claude Code, T3 Code
      ];
    }
  );

  syncScript = pkgs.writeShellScriptBin "sync-agent-skills" ''
    set -euo pipefail
    export PATH="${lib.makeBinPath [ pkgs.git ]}:$PATH"
    export GIT_TERMINAL_PROMPT=0
    export GIT_ASKPASS="${pkgs.coreutils}/bin/true"
    export GIT_HTTP_LOW_SPEED_LIMIT=1000
    export GIT_HTTP_LOW_SPEED_TIME=20
    exec ${pkgs.python3}/bin/python3 ${./sync.py} "${skillsConfig}" "$@"
  '';
in
{
  home = {
    packages = [ syncScript ];

    file = {
      ".claude/CLAUDE.md".source = link agentsMd;
      ".claude/rules/pstack-models.md".source = link pstackModelsMd;
      ".codex/AGENTS.md".source = link agentsMd;
      ".gemini/config/GEMINI.md".source = link agentsMd;
    };

    # Run after linkGeneration so old home.file skill symlinks are cleaned up first
    activation.syncAgentSkills = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      run ${syncScript}/bin/sync-agent-skills || warnEcho "agent skills sync failed"
    '';
  };
}
