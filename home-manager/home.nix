{ config, pkgs, ... }:
let

  zshrc = ''
    # Kiro CLI pre block. Keep at the top of this file.
    [[ -f "''${HOME}/Library/Application Support/kiro-cli/shell/zshrc.pre.zsh" ]] && builtin source "''${HOME}/Library/Application Support/kiro-cli/shell/zshrc.pre.zsh"

    export EDITOR="nvim"

    # Oh My Zsh config
    ZSH_THEME="robbyrussell"
    plugins=(git brew kubectl aws bun github npm)

    bindkey -v

  '';
  postzshrc = ''
    eval "$(atuin init zsh)"

    # zsh-autosuggestions
    source /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh
  '';

  randomAliases = ''
    #/usr/bin/env zsh

    alias awswho="aws sts get-caller-identity"

    alias configs="code $(dirname $0)"
    function delete-untracked-interactive() {
        git reset
        #fzf loop to delete untracked files
        while true; do
            untracked_files=$(git ls-files --others --exclude-standard)
            if [ -z "$untracked_files" ]; then
                echo "No untracked files to delete."
                return
            fi
            file=$(echo "$untracked_files" | fzf --prompt="Select file to delete (Ctrl+C to exit): ")
            if [ -z "$file" ]; then
                break
            fi
            rm "$file"
        done
    }

    function flakebuild() {
      is_staged=$(git diff --cached --name-only)
      if [[ -n $is_staged ]]; then
        echo "Saving staged state"
        save_staged_state_and_reset
        echo "Adding all files"
      fi
      git add -A
      echo "Building flake"
      nix build $@
      git reset
      if [[ -n $is_staged ]]; then
        echo "Staged state reapply"
        apply_staged_state
      fi
    }

    function flakeupdate() {
      is_staged=$(git diff --cached --name-only)
      if [[ -n $is_staged ]]; then
        echo "There are staged changes. Please commit or stash them before updating the flake."
        return 1
      fi
      nix flake update
      git add flake.lock
      git commit --edit --message="Update flake"
    }

    alias dirrel="direnv reload"

  '';

  # Custom environment + aliases that previously lived only in the deployed
  # ~/.zshrc (the source had drifted from what was applied). Restored here so a
  # rebuild keeps them, plus the lfg tmux wrappers for cy/codexy.
  customExtra = ''
    # kubectl / cursor shortcuts
    alias kc='kubectl'
    alias c='cursor .'

    # libpq
    export PATH="/opt/homebrew/opt/libpq/bin:$PATH"

    # bun
    [ -s "$HOME/.bun/_bun" ] && source "$HOME/.bun/_bun"
    export BUN_INSTALL="$HOME/.bun"
    export PATH="$BUN_INSTALL/bin:$PATH"

    # Windsurf
    export PATH="$HOME/.codeium/windsurf/bin:$PATH"

    # rbenv
    export PATH="$HOME/.rbenv/bin:$PATH"
    eval "$(rbenv init -)"

    # Git add+commit+push, and stash+pull+pop
    alias gacp='git add . && git commit -m "." && git push'
    alias gsp='git stash && git pull && git stash pop'

    # Stable cross-network aliases. ~/.ssh/config routes both through Cloudflare
    # Access. Interactive shells use mosh-bridged (mosh with its UDP carried inside
    # the ssh stream — predictive local echo, survives roaming; see
    # ~/dev/personal/lfg/scripts/mosh-bridged). `ssh pro` / `ssh air` still work
    # for plain commands, scp, and as the fallback.
    alias air='mosh-bridged air'
    alias airt='mosh-bridged air -- /bin/sh -c "PATH=/opt/homebrew/bin:/usr/local/bin:\$PATH exec tmux attach"'
    alias pro='mosh-bridged pro'
    alias prot='mosh-bridged pro -- /bin/sh -c "PATH=/opt/homebrew/bin:/usr/local/bin:\$PATH exec tmux attach"'
    alias sshair='ssh air'
    alias sshpro='ssh pro'

    # Launch a CLI agent inside a tmux session so the lfg control plane can see
    # it. lfg enumerates agent processes and walks each one's parent chain to
    # find its tmux pane (tmuxTargetForPid). A pane is what lets lfg scrape the
    # interactive prompt panel and detect when the agent is actively running; a
    # bare (non-tmux) launch has no pane, so lfg can't show its running status or
    # answer its prompts. If we're already inside tmux, just run it in the
    # current pane — it's already pane-backed.
    _lfg_tmux_agent() {
      local tag="$1"; shift
      if [[ -n "$TMUX" ]]; then
        "$@"
      else
        tmux new-session -s "''${tag}-$(date +%H%M%S)-$$" "$@"
      fi
    }

    # Claude in yolo mode (tmux-wrapped for lfg visibility)
    cy() { _lfg_tmux_agent cy claude --dangerously-skip-permissions "$@"; }
    # Codex in yolo mode (tmux-wrapped for lfg visibility)
    # --dangerously-bypass-hook-trust: codex gates each hook behind a
    # trusted_hash in ~/.codex/config.toml and skips untrusted ones SILENTLY —
    # measured: exit 0, rollout written, nothing fired. Without it lfg gets no
    # turn state and no SessionEnd for codex sessions, so a closed session is
    # only detected when its lease expires 90s later. lfg passes the same flag
    # when it spawns codex (managedCodexSessionArgv, lfg/src/tmux.ts), so
    # hand-started and lfg-started sessions behave identically.
    codexy() { _lfg_tmux_agent codexy codex --yolo --dangerously-bypass-hook-trust "$@"; }

    # pnpm
    export PNPM_HOME="$HOME/Library/pnpm"
    case ":$PATH:" in
      *":$PNPM_HOME:"*) ;;
      *) export PATH="$PNPM_HOME:$PATH" ;;
    esac

    # idb (Facebook iOS Development Bridge)
    export PATH="$HOME/Library/Python/3.9/bin:$PATH"

    export CLAUDE_CODE_MAX_OUTPUT_TOKENS=64000

    # maestro
    export PATH="$PATH:$HOME/.maestro/bin"

    # OpenClaw completion
    [ -f "$HOME/.openclaw/completions/openclaw.zsh" ] && source "$HOME/.openclaw/completions/openclaw.zsh"

    # Kiro CLI post block. Keep at the bottom of this file.
    [[ -f "''${HOME}/Library/Application Support/kiro-cli/shell/zshrc.post.zsh" ]] && builtin source "''${HOME}/Library/Application Support/kiro-cli/shell/zshrc.post.zsh"
  '';
in {
  home.username = "eugenechan";
  home.homeDirectory = "/Users/eugenechan";
  home.stateVersion = "24.05";

  home.packages = [
    pkgs.htop
    pkgs.nerdfonts
    pkgs.atuin
    pkgs.zsh
    pkgs.btop
    pkgs.neovim
    pkgs.tmux
    pkgs.k9s
    pkgs.docker
    pkgs.nodejs
    pkgs.nodePackages_latest.vercel
    pkgs.pnpm
    pkgs.gh
    pkgs.spotify
    pkgs.postman
    pkgs.nixfmt
    pkgs.magic-wormhole-rs
    pkgs.lens
    pkgs.awscli
    pkgs.docker-client
    pkgs.pipx
  ];
  programs.home-manager.enable = true;

  programs.zsh = {
    enable = true;

    initExtraFirst = zshrc;
    initExtra = postzshrc + randomAliases + customExtra;

    shellAliases = {
      "reload-home-manager" =
        "zsh -c 'cd ~/dev/dotfiles/home-manager && nix --extra-experimental-features nix-command --extra-experimental-features flakes run home-manager/release-24.05 -- switch --flake ~/dev/dotfiles/home-manager#home --extra-experimental-features nix-command --extra-experimental-features flakes' && zsh";
    };
    oh-my-zsh = { enable = true; };
  };

  programs.tmux = {
    enable = true;
    extraConfig = ''

      set -g default-terminal "xterm-256color"
      set -ga terminal-overrides ",*256col*:Tc"
      set -ga terminal-overrides '*:Ss=\E[%p1%d q:Se=\E[ q'
      set-environment -g COLORTERM "truecolor"

      # Mouse works as expected
      set-option -g mouse on
      # easy-to-remember split pane commands
      bind | split-window -h -c "#{pane_current_path}"
      bind - split-window -v -c "#{pane_current_path}"
      bind c new-window -c "#{pane_current_path}"
    '';
  };

  programs.starship = {
    enable = true;
    settings = { kubernetes.disabled = false; };
  };
  programs.git = {
    enable = true;
    userName = "eugenechantk";
    userEmail = "me@eugenechantk.me";
    extraConfig = { push = { autoSetupRemote = true; }; };
  };
  programs.direnv = {
    enable = true;
    enableZshIntegration = true;
    nix-direnv.enable = true;
  };

  home.sessionVariables = { REDITOR = "nvim"; };

}
