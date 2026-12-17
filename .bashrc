#!/bin/bash
# uncomment the folowing and last 2 lines to profile startup
# PS4='+ $EPOCHREALTIME\011 '
# exec 3>&2 2>/tmp/bashstart.$$.log
# set -x

[[ $- == *i* ]] || return

shopt -s histappend # append to history instead of overwrite
shopt -s cmdhist    # save multiline cmds in history
shopt -s cdspell    # spellcheck cd
shopt -s extglob    # bash extended globbing
shopt -s checkhash  # rehash the PATH when command not found
set -o noclobber    # no clobber of files on redirect >| override
set -o vi           # use a vi-style command line editing interface

# [[ $- == *i* ]] && source ${HOME}/.local/share/blesh/ble.sh --noattach

export HISTCONTROL=ignorespace:erasedups  # skip space cmds and dupes in history
export HISTFILE="$HOME/.bash_history"
export HISTFILESIZE=1000000
export HISTSIZE=${HISTFILESIZE}
export HISTTIMEFORMAT="%F %T: "
export DBHISTORY=true
export DBHISTORYFILE="$HOME/.dbhist"
export starship_precmd_user_func=_bash_history_sync
CDPATH=.:"$HOME"
GPG_TTY=$(tty)
export GPG_TTY

function history {
    _bash_history_sync
    builtin history "$@"
}

function _bash_history_sync {
    builtin history -a
    HISTFILESIZE=$HISTSIZE
    builtin history -c
    builtin history -r
}

# hex to decimal and vice-versa
function h2d {
    echo $((16#$@))
}
function d2h {
    echo $((0x$@))
}

function autoCompleteHostname {
    local hosts
    hosts=$({
        awk '$1 !~ /^\|/ {split($1,a,","); gsub(/^\[|\]:.*$/,"",a[1]); print a[1]}' "$HOME/.ssh/known_hosts"
        awk 'tolower($1)=="host" {for (i=2;i<=NF;i++) if ($i !~ /[*?!]/) print $i}' "$HOME/.ssh/config"
    } 2>/dev/null | sort -u)
    # shellcheck disable=SC2207
    COMPREPLY=($(compgen -W "$hosts" -- "${COMP_WORDS[COMP_CWORD]}"))
}

function cd {
    case $1 in
    ....)
        builtin cd ../../.. || return
        ;;
    ...)
        builtin cd ../.. || return
        ;;
    *)
        builtin cd "$@" || return
        ;;
    esac
}

function ip2hex {
    local ip="$1"
    echo "$ip" |
        awk -F. \
            '{ for ( i=1; i<=NF; ++i ) printf ("%02x", $i % 256); print "" }'
}

function spinner {
    i=1
    sp="/-\|"
    echo -n ' '
    while true; do
        echo -en "\b${sp:i++%${#sp}:1}"
    done
}

function ip2origin {
    if [[ -z "$1" ]]; then
        echo "Usage: $0 IP" >&2
        return 1
    else
        ipary=("${1//./ }")
        if ! command -v dig &> /dev/null; then
            echo "Error: dig command not found" >&2
            return 1
        fi
        dig +short "${ipary[3]}"."${ipary[2]}"."${ipary[1]}"."${ipary[0]}".origin.asn.cymru.com TXT
    fi
}

function ip2peer {
    if [[ -z "$1" ]]; then
        echo "Usage: $0 IP" >&2
        return 1
    else
        ipary=("${1//./ }")
        if ! command -v dig &> /dev/null; then
            echo "Error: dig command not found" >&2
            return 1
        fi
        dig +short "${ipary[3]}"."${ipary[2]}"."${ipary[1]}"."${ipary[0]}".peer.asn.cymru.com TXT
    fi
}

function asninfo {
    if [[ -z "$1" ]]; then
        echo "Usage: $0 AS#####" >&2
        return 1
    else
        if ! command -v dig &> /dev/null; then
            echo "Error: dig command not found" >&2
            return 1
        fi
        dig +short "$1.asn.cymru.com" TXT
    fi
}

function surootx {
    xauth list | while read -r XAUTH; do
        echo "add $XAUTH" | sudo xauth
    done
    sudo -i
}

function httpcompression {
    if [[ -z "$1" ]]; then
        echo "Usage: $0 <URL>" >&2
        return 1
    fi
    if ! command -v curl &> /dev/null; then
        echo "Error: curl command not found" >&2
        return 1
    fi
    local encoding
    encoding="$(curl -LIs -H 'User-Agent: Mozilla/5 Gecko' -H 'Accept-Encoding: gzip,deflate,compress,sdch' "$1" 2>/dev/null |
        grep '^Content-Encoding:')" &&
        echo "$1 is encoded using ${encoding#* }" ||
        echo "$1 is not using any encoding"
}

function dataurl {
    if [[ -z "$1" ]]; then
        echo "Usage: $0 <file>" >&2
        return 1
    fi
    if [[ ! -f "$1" ]]; then
        echo "Error: File not found: $1" >&2
        return 1
    fi
    local mimeType
    mimeType="$(file -b --mime-type "$1")" || {
        echo "Error: Could not determine MIME type" >&2
        return 1
    }
    if [[ $mimeType == text/* ]]; then
        mimeType="${mimeType};charset=utf-8"
    fi
    echo "data:${mimeType};base64,$(openssl base64 -in "$1" | tr -d '\n')"
}

function base64url {
    base64 -w 0 | tr '+/' '-_' | tr -d '='
}

function gz {
    echo "orig size (bytes): "
    wc -c "$1"
    echo "gzipped size (bytes): "
    gzip -c "$1" | wc -c
}

function digga {
    dig +nocmd "$1" any +multiline +noall +answer
}

function genpass {
    local length=${1-8}
    if command -v openssl >/dev/null; then
        openssl rand -base64 "$length" | cut -c "1-$length"
    else
        local MATRIX="HpZldxsG47f0W9gNaLRTQjhUwnvPtD5eAzr6k@EyumB3@K^cbOCV+SFJoYi2q@MIX81"
        local PASS=""
        local n=1
        while [ ${n} -le "$length" ]; do
            PASS="$PASS${MATRIX:$((RANDOM % ${#MATRIX})):1}"
            n=$((n + 1))
        done
        echo "$PASS"
    fi
}

function highlight {
    declare -A fg_color_map
    fg_color_map[black]=30
    fg_color_map[red]=31
    fg_color_map[green]=32
    fg_color_map[yellow]=33
    fg_color_map[blue]=34
    fg_color_map[magenta]=35
    fg_color_map[cyan]=36
    fg_color_map[white]=37

    fg_c=$(echo -e "\e[1;${fg_color_map[$1]}m")
    c_rs=$'\e[0m'
    sed -u s"/$2/$fg_c&$c_rs/g"
}

function tcpknock {
    if [[ -z ${1:-} || -z ${2:-} ]]; then
        echo "Usage: $0 <host> <port>" >&2
        return 1
    fi
    local host=$1
    local port=$2
    if ! command -v timeout &> /dev/null; then
        echo "Error: timeout command not found" >&2
        return 1
    fi
    timeout 1 bash -c "</dev/tcp/$host/$port &> /dev/null" &&
        echo "$host: port $port is open" ||
        echo "$host: port $port is closed"
}

function tlsdates {
    if [[ -z ${1:-} || -z ${2:-} ]]; then
        echo "Usage: $0 <host> <port>" >&2
        return 1
    fi
    local host=$1
    local port=$2
    if ! command -v openssl &> /dev/null; then
        echo "Error: openssl command not found" >&2
        return 1
    fi
    echo | openssl s_client -servername "${host}" -connect "${host}:${port}" 2>/dev/null | openssl x509 -noout -dates
}

function truecolor {
    printf "\x1b[38;2;255;100;0mTRUECOLOR\x1b[0m\n"
}

function is_in_git_repo {
    git rev-parse HEAD >/dev/null 2>&1
}

function fzf-down {
    fzf --height 50% --min-height 20 --border --bind ctrl-/:toggle-preview "$@"
}

function _gf {
    is_in_git_repo || return
    git -c color.status=always status --short |
        fzf-down -m --ansi --nth 2..,.. \
            --preview '(git diff --color=always -- {-1} | sed 1,4d; cat {-1})' |
        cut -c4- | sed 's/.* -> //'
}

function _gb {
    is_in_git_repo || return
    git branch -a --color=always | grep -v '/HEAD\s' | sort |
        fzf-down --ansi --multi --tac --preview-window right:70% \
            --preview 'git log --oneline --graph --date=short --color=always --pretty="format:%C(auto)%cd %h%d %s" $(sed s/^..// <<< {} | cut -d" " -f1)' |
        sed 's/^..//' | cut -d' ' -f1 |
        sed 's#^remotes/##'
}

function _gt {
    is_in_git_repo || return
    git tag --sort -version:refname |
        fzf-down --multi --preview-window right:70% \
            --preview 'git show --color=always {}'
}

function _gh {
    is_in_git_repo || return
    git log --date=short --format="%C(green)%C(bold)%cd %C(auto)%h%d %s (%an)" --graph --color=always |
        fzf-down --ansi --no-sort --reverse --multi --bind 'ctrl-s:toggle-sort' \
            --header 'Press CTRL-S to toggle sort' \
            --preview 'grep -o "[a-f0-9]\{7,\}" <<< {} | xargs git show --color=always' |
        grep -o "[a-f0-9]\{7,\}"
}

function _gr {
    is_in_git_repo || return
    git remote -v | awk '{print $1 "\t" $2}' | uniq |
        fzf-down --tac --preview \
            'git log --oneline --graph --date=short --pretty="format:%C(auto)%cd %h%d %s" {1}' |
        cut -d$'\t' -f1
}

function _gs {
    is_in_git_repo || return
    git stash list | fzf-down --reverse -d: --preview \
        'git show --color=always {1}' |
        cut -d: -f1
}

function git2http {
    if [[ -n "$1" ]]; then
        echo "$1" | sed -e 's/\:/\//' -e 's/git@/https:\/\//'
        return
    elif [[ ! -t 0 ]]; then
        cat </dev/stdin | sed -e 's/\:/\//g' -e 's/git@/https:\/\//g'
    else
        echo "Usage: $0 git@somegithost:Path/Repo.git"
        return
    fi
    echo
    return
}

function gitremotehead {
    if [[ -z ${1:-} ]]; then
        echo "Usage: $0 <giturl>" >&2
        return 1
    fi
    local giturl=$1
    git ls-remote --symref "$giturl" HEAD | awk '/^ref:/ {print $2}' | awk -F/ '{print $3}'
}

goremote() {
  local remote url
  remote="${1:-origin}"

  if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    echo "goremote: not inside a git repository" >&2
    return 1
  fi

  url=$(git remote get-url "$remote" 2>/dev/null)
  if [ -z "$url" ]; then
    echo "goremote: no remote named '$remote'" >&2
    return 1
  fi

  url=$(printf '%s\n' "$url" \
    | sed -E 's#^git@([^:]+):#https://\1/#; s#^ssh://git@([^/]+)/#https://\1/#; s#^git://([^/]+)/#https://\1/#; s#\.git$##')

  echo "Opening $url"
  open "$url"
}

function scold_git_checkout() {
        if [ "$1" != "git" ]; then
                return 0
        fi
        if [ "$2" != "checkout" ] && [ "$2" != "co" ]; then
                return 0
        fi
        cat >&2 <<EOF
////// DON'T use git checkout! //////
The 'git checkout' command of git has been replaced with two other
commands: 'git switch' and 'git restore'. You used:
        $@
EOF
        if [ "$3" == "-b" ]; then
                PASTESAFE="$(printf "%q " "${@:4}")"
                cat >&2 <<EOF
You should use the following:
        git switch -c $PASTESAFE
EOF
        elif [ "$3" == "--" ]; then
                PASTESAFE="$(printf "%q " "${@:4}")"
                cat >&2 <<EOF
You should use the following:
        git restore $PASTESAFE
EOF
        else
                PASTESAFE="$(printf "%q " "${@:3}")"
                cat >&2 <<EOF
You can try the following:
        git switch $PASTESAFE
EOF
        fi
        return 1
}

function git {
    scold_git_checkout git "$@" && command git "$@"
}

if [[ $- =~ i ]]; then
    bind '"\er": redraw-current-line'
    bind '"\C-g\C-f": "$(_gf)\e\C-e\er"'
    bind '"\C-g\C-b": "$(_gb)\e\C-e\er"'
    bind '"\C-g\C-t": "$(_gt)\e\C-e\er"'
    bind '"\C-g\C-h": "$(_gh)\e\C-e\er"'
    bind '"\C-g\C-r": "$(_gr)\e\C-e\er"'
    bind '"\C-g\C-s": "$(_gs)\e\C-e\er"'
fi

# Platform Specific Aliases here
case $OSTYPE in
darwin*)
    command -v gls >/dev/null && alias ls="gls --color=auto"
    alias yesterday='date -v-1d +"%A %B %d, %Y"'
    alias eject='hdiutil eject'
    alias cpwd='pwd|xargs echo -n|pbcopy'
    alias locate='mdfind -name'
    alias preview='open -a Preview'
    alias xcode='open -a Xcode'
    alias filemerge='open -a FileMerge'
    alias safari='open -a Safari'
    alias firefox='open -a Firefox'
    alias chrome='open -a "Google Chrome"'
    alias finder='open -a Finder '
    alias textedit='open -a TextEdit'
    alias ldd='otool -L'
    alias md5sum='md5'
    alias sha1sum='shasum'
    #alias docker='podman'
    function flushdns {
        sudo dscacheutil -flushcache
        sudo killall -HUP mDNSResponder
    }
    function brew-up {
        brew update && brew upgrade && brew cleanup
    }
    function mise-up {
        mise self-update
        mise plugins update --all
    }
    function vim-up {
        vim +PlugUpgrade +PlugUpdate +PlugClean +qall
    }
    function daily-up {
        command -v brew >/dev/null && { brew update && brew upgrade && brew cleanup; }
        command -v mise >/dev/null && mise upgrade
        command -v sf >/dev/null && sf update
        [ -f ~/.vim/autoload/plug.vim ] && vim +PlugUpgrade +PlugUpdate +PlugClean +qall
    }
    function f { open -a "Finder" "${1-.}"; }
    function pdfman() {
        mandoc -T pdf "$(/usr/bin/man -w "$@")" | open -fa Preview
    }
    function note {
        local text
        if [ -t 0 ]; then # argument
            text="$1"
        else # pipe
            text=$(cat)
        fi
        body=$(echo "$text" | sed -E 's|$|<br>|g')
        osascript >/dev/null <<EOF
            tell application "Notes"
                tell account "iCloud"
                    tell folder "Notes"
                        make new note with properties {name:"$text", body:"$body"}
                    end tell
                end tell
            end tell
EOF
    }

    function remind {
        local text
        if [ -t 0 ]; then
            text="$1" # argument
        else
            text=$(cat) # pipe
        fi
        osascript >/dev/null <<EOF
                    tell application "Reminders"
                    tell the default list
                        make new reminder with properties {name:"$text"}
                        end tell
                    end tell
EOF
    }

    function puts() {
      ruby -rdate -e "puts $*"
    }
    function 64font {
        openssl base64 -in "$1" | awk -v ext="${1#*.}" '{ str1=str1 $0 }END{ print "src:url(\"data:font/"ext";base64,"str1"\")  format(\"woff\");" }' | pbcopy
        echo "$1 encoded as font and copied to clipboard"
    }
    ;;
linux*)
    # shellcheck source=/dev/null
    [[ -f /etc/bashrc ]] && source /etc/bashrc
    alias ls="ls --color=auto"
    alias yesterday='date -d yesterday +"%A %B %d, %Y"'
    ;;
esac

alias idle='while true ; do uname -a ; uptime ; sleep 30 ; done'
alias ipsort='sort  -n -t . -k 1,1 -k 2,2 -k 3,3 -k 4,4'
alias j='jobs -l'
alias sl=ls
alias today='date +"%A, %B %d, %Y"'
alias epoch='date +%s'
alias rot13='tr a-zA-Z n-za-mN-ZA-M'
alias badge="tput bel"
alias op-logout='op signout && unset OP_SESSION_example'
alias serveit='ruby -run -e httpd . -p 8000'
alias dtig='GIT_DIR="${HOME}/.dotfiles" GIT_WORK_TREE="${HOME}" tig'
alias x='eza --all --long --header --group --group-directories-first --time-style long-iso --git --git-ignore'
alias x1='eza --oneline --all --group-directories-first'
alias xt='eza --tree'
alias vim-update='vim +PlugUpgrade +PlugUpdate +PlugClean +qall!'
alias yaml2json="ruby -ryaml -rjson -e 'puts JSON.pretty_generate(YAML.load(ARGF))'"
alias weather='curl wttr.in/indianapolis'

# shellcheck source=/dev/null
[[ -r ${HOMEBREW_PREFIX:-}/etc/profile.d/bash_completion.sh ]] && source "${HOMEBREW_PREFIX:-}/etc/profile.d/bash_completion.sh"
if ! declare -F __git_complete >/dev/null; then
  if declare -F _comp_load >/dev/null; then
    _comp_load git 2>/dev/null
  elif declare -F __load_completion >/dev/null; then
    __load_completion git 2>/dev/null
  fi
fi
declare -F __git_complete >/dev/null || {
  # shellcheck source=/dev/null
  [[ -r /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash ]] && source /Library/Developer/CommandLineTools/usr/share/git-core/git-completion.bash
}
if declare -F __git_complete >/dev/null; then
  __git_complete dotfiles __git_main
  _dotfiles_complete() { GIT_DIR="${HOME}/.dotfiles" GIT_WORK_TREE="${HOME}" __git_wrap__git_main "$@"; }
  complete -o bashdefault -o default -o nospace -F _dotfiles_complete dotfiles
fi
complete -F autoCompleteHostname ssh
command -v vault >/dev/null && complete -C vault vault

if command -v mise >/dev/null; then
    eval "$(mise activate bash)"
    # shellcheck source=/dev/null
    [[ -f ${HOMEBREW_PREFIX:-}/opt/mise/etc/bash_completion.d/mise ]] && source "${HOMEBREW_PREFIX}/opt/mise/etc/bash_completion.d/mise"
fi
command -v atuin >/dev/null && eval "$(atuin init bash --disable-up-arrow)"
command -v starship >/dev/null && eval "$(starship init bash)"
command -v direnv >/dev/null && eval "$(direnv hook bash)"
# eval "$(navi widget bash)"
#[ -f ~/.fzf.bash ] && source ~/.fzf.bash
[[ -f ~/.local/share/bash-surround/inputrc-surround ]] && bind -f ~/.local/share/bash-surround/inputrc-surround

# shellcheck source=/dev/null
for f in ~/.config/op/plugins.sh ~/.rtfm.launch ~/.shelloracle.bash ~/.bash.d/*.sh ~/.bashrc-local; do
    [[ -f $f ]] && source "$f"
done
unset f

# set +x
# exec 2>&3 3>&-
# devbar-managed-start
export NODE_EXTRA_CA_CERTS="$HOME/.devbar/certs/corporate-ca-bundle.pem"
# devbar-managed-end

# >>> mhtc-telemetry >>>
export PATH='/Users/tholt/.mh-telemetry-collector-aisuite/telemetry/opencode-shim':"$PATH"
# <<< mhtc-telemetry <<<

# >>> aisuite >>>
export NODE_USE_SYSTEM_CA="1"
export UV_NATIVE_TLS="true"
export PATH="$PATH:/Users/tholt/.aisuite/bin:/Users/tholt/.aisuite/bin/aliases"
# <<< aisuite <<<


# Added by Antigravity CLI installer
export PATH="/Users/twh/.local/bin:$PATH"

# claude-local: Claude Code against the Windows box Unsloth Studio (Qwen4-35B-A3B),
# routed through the local claude-code-router gateway (127.0.0.1:3456), which
# translates Anthropic -> OpenAI (LM Studio's own Anthropic endpoint 500s on
# Claude Code requests). Normal `claude` stays on Claude Pro OAuth; these
# vars scope to this call only. The CCR client key is read from CCR's local
# config DB at call time, never stored in this file.
claude-local() {
    ANTHROPIC_BASE_URL=http://127.0.0.1:3456 \
    ANTHROPIC_AUTH_TOKEN="$(sqlite3 "$HOME/.claude-code-router/config.sqlite" "select encrypted_key from api_keys where id='local-gateway'")" \
    ANTHROPIC_MODEL=unsloth-win/unsloth/Qwen4-35B-A3B-GGUF \
    ANTHROPIC_SMALL_FAST_MODEL=unsloth-win/unsloth/Qwen4-35B-A3B-GGUF \
    command claude "$@"
}
