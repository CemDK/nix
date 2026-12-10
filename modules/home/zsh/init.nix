{
  pkgs,
  config,
  lib,
}:
lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
  alias activate-settings="/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u"
  eval "$(/opt/homebrew/bin/brew shellenv)"

  # On Linux programs.direnv provides the zsh hook; on Darwin direnv comes from brew
  if command -v direnv > /dev/null; then
    eval "$(direnv hook zsh)";
  fi
''
+ lib.optionalString config.targets.genericLinux.enable ''
  alias pbcopy='xclip -selection clipboard'
''
