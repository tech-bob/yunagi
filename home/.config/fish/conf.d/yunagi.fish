# Yunagi: Pure prompt, eza icons, autopair, no greeting

# Only in interactive sessions
status is-interactive; or exit

# --- No greeting -------------------------------------------------------------
# fastfetch is still available as a command.
function fish_greeting
end

# --- eza (ls with icons), same aliases as CachyOS ---------------------------
if type -q eza
    # --header names the columns: Permissions, Size, User, Group, Date Modified, Name
    alias ls='eza -alg --header --color=always --group-directories-first --icons=auto'  # default listing
    alias la='eza -a  --color=always --group-directories-first --icons=auto'  # all files/directories
    alias ll='eza -lg  --header --color=always --group-directories-first --icons=auto'  # long format
    alias lt='eza -aT --color=always --group-directories-first --icons=auto'  # tree view
    alias l.="eza -a | grep -e '^\.'"                                     # dotfiles only
end

# --- Colored grep -----------------------------------------------------------
alias grep='grep --color=auto'

