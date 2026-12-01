# hyprland-config: a plain fish shell. Own extras go in ~/.config/hyprland-config/shell.fish or conf.d/.
if status is-interactive
    # Direnv + Zoxide
    command -v direnv &> /dev/null && direnv hook fish | source
    command -v zoxide &> /dev/null && zoxide init fish --cmd cd | source

    # Better ls
    command -v eza &> /dev/null && alias ls='eza --icons --group-directories-first -1'

    # Path
    fish_add_path ~/.local/bin
    fish_add_path ~/.cargo/bin
    fish_add_path ~/go/bin

    # Env
    set -gx GTK_USE_PORTAL 1
    set -gx MOZ_ENABLE_WAYLAND 1
    command -v qt6ct &> /dev/null && set -gx QT_QPA_PLATFORMTHEME qt6ct
    set -gx DOTNET_ROOT $HOME/.dotnet

    # Controls: Ctrl+R history, Ctrl+T files, Alt+C folders (fzf)
    if command -v fzf &> /dev/null
        set -gx FZF_DEFAULT_OPTS '--height 40% --reverse --no-separator --info inline-right --color 16'
        set -gx FZF_CTRL_R_OPTS '--with-nth=3..' # commands only, no timestamps
        fzf --fish | source
    end

    # Copy files with a progress bar. `dl <url>` downloads with one (bin/hc-dl).
    command -v rsync &> /dev/null && abbr cpv 'rsync -ah --info=progress2'
    abbr dl 'hc-dl'

    # Git tools
    abbr lg 'lazygit'
    abbr gd 'git diff'
    abbr ga 'git add .'
    abbr gc 'git commit -am'
    abbr gl 'git log'
    abbr gs 'git status'
    abbr gst 'git stash'
    abbr gsp 'git stash pop'
    abbr gp 'git push'
    abbr gpl 'git pull'
    abbr gsw 'git switch'
    abbr gsm 'git switch main'
    abbr gb 'git branch'
    abbr gbd 'git branch -d'
    abbr gco 'git checkout'
    abbr gsh 'git show'

    # Lists, with eza
    abbr l 'ls'
    abbr ll 'ls -l'
    abbr la 'ls -a'
    abbr lla 'ls -la'

    # Common commands
    abbr c 'clear'
    abbr h 'history'
    command -v expac &> /dev/null && abbr pacsize 'expac -H M "%m\t%n" $(\pacman -Qeq) | sort -h -r'
    command -v expac &> /dev/null && abbr pacsizefull 'expac -H M "%m\t%n" | sort -h -r'

    # NixOS
    command -v nixos-rebuild &> /dev/null && abbr nbs 'sudo nixos-rebuild switch'
    command -v nixos-rebuild &> /dev/null && abbr ndir 'cd /etc/nixos'
    command -v nixos-rebuild &> /dev/null && abbr nc 'sudo nix-env --profile /nix/var/nix/profiles/system --delete-generations +3 && sudo nix-store --gc'

    test -r ~/.config/hyprland-config/shell.fish; and source ~/.config/hyprland-config/shell.fish
end
