# ~/.config/zsh/integrations.zsh — third-party tool hooks. Sourced by .zshrc
# after the PATH export so the tools are findable. Internal order matters:
# fzf binds Ctrl-R, and atuin must come AFTER so its Ctrl-R/Up-arrow win.

## Prompt — starship (each OS's zsh module disables the default `prompt suse`
## so this wins cleanly).
eval "$(starship init zsh)"

## Smart cd — zoxide, jump with `j <dir>`.
eval "$(zoxide init zsh --cmd j)"

## direnv — per-directory envs (guarded: not provisioned on every host yet).
command -v direnv > /dev/null && eval "$(direnv hook zsh)"

## devenv — per-project Nix dev environments (devenv.sh). Native cd-activation
## via the 2.1+ hook, no .envrc/direnv involved; trust a project once with
## `devenv allow`, revoke with `devenv revoke`. Guarded like direnv above.
command -v devenv > /dev/null && eval "$(devenv hook zsh)"

## fd/tree come from the user package set (each OS's user-packages module).
export FZF_DEFAULT_COMMAND="fd --type f"
export FZF_DEFAULT_OPTS="--height 40% --prompt ⟫"
export FZF_ALT_C_COMMAND="fd --type d"
export FZF_ALT_C_OPTS="--preview 'tree -C {} | head -200'"

## fzf keybindings + completion (binds Ctrl-R; atuin below must come AFTER so its Ctrl-R/Up-arrow win).
command -v fzf > /dev/null && source <(fzf --zsh)

## atuin — fuzzy history search (Ctrl-R + Up-arrow), config at ~/.config/atuin/config.toml.
eval "$(atuin init zsh)"

## lazygit in herdr terminals — herdr answers XTVERSION as "ghostty" but can't
## draw the branch drawing glyphs lazygit then uses for the commit graph, so
## layer ~/.config/lazygit/herdr.yml (classic graph) over lazygit's own config
## (that file explains). LG_CONFIG_FILE replaces lazygit's default list and every
## file in it must exist, so add config.yml only when it does. snacks.nvim keeps
## LG_CONFIG_FILE and appends its theme, so <leader>gg gets it too.
if [[ -n ${HC_TERMINAL_ID-} && -z ${LG_CONFIG_FILE-} && -r $HOME/.config/lazygit/herdr.yml ]]; then
  if [[ $OSTYPE == darwin* && -z ${XDG_CONFIG_HOME-} ]]; then
    _lg_config="$HOME/Library/Application Support/lazygit/config.yml"
  else
    _lg_config="${XDG_CONFIG_HOME:-$HOME/.config}/lazygit/config.yml"
  fi
  [[ -f $_lg_config ]] || _lg_config=
  export LG_CONFIG_FILE="${_lg_config:+$_lg_config,}$HOME/.config/lazygit/herdr.yml"
  unset _lg_config
fi
