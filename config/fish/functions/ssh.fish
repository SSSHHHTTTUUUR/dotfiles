# kitten ssh only works inside kitty. An alias broke ssh in other terminals.
function ssh
    if set -q KITTY_WINDOW_ID; and isatty stdin
        kitten ssh $argv
    else
        command ssh $argv
    end
end
