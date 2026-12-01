function fish_prompt --description 'path, git branch, ">" (red after a failed command)'
    set -l last $status
    set -g __fish_git_prompt_showdirtystate ''
    printf '%s%s%s%s' (set_color cyan) (prompt_pwd --full-length-dirs 2) (set_color brblack) (fish_git_prompt ' %s')
    if test $last -ne 0
        set_color red
    else
        set_color normal
    end
    printf ' > '
    set_color normal
end
