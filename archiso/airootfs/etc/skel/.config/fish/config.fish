# Configuración Fish para Aphelio OS
if status is-interactive
    set -g fish_greeting ""

    alias ll='ls -la --color=auto'
    alias grep='rg'
    alias vim='nvim'

    if command -v starship &>/dev/null
        starship init fish | source
    end
end
