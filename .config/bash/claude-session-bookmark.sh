#!/bin/bash

# Bookmarks for long-running Claude Code sessions, resumed by name with claude --resume "<title>".
# The directory is stored because resuming by name only searches the current repository.
# Every change is appended to history.tsv, so a line removed or overwritten by mistake can be
# copied back from there.

function __csb_file() {
  printf '%s/claude-session-bookmark/bookmarks.tsv' "${XDG_DATA_HOME:-$HOME/.local/share}"
}

function __csb_log() {
  local op=$1 now line
  now=$(date '+%Y-%m-%dT%H:%M:%S')
  while IFS= read -r line; do
    if [ -n "$line" ]; then
      printf '%s\t%s\t%s\n' "$now" "$op" "$line"
    fi
  done >>"$(dirname "$(__csb_file)")/history.tsv"
}

function __csb_help() {
  cat <<'EOF'
csb is short for claude-session-bookmark.

csb                                       pick a bookmark with fzf and resume it
csb ls                                    list bookmarks
csb add [--dir D] [--model M] [--effort E] [--date YYYY-MM-DD] TITLE...
                                          add a bookmark, or update one with the same title;
                                          an update keeps the values of the options not given,
                                          and a new one defaults to the current directory, opus,
                                          the current session's effort or xhigh, and today
csb rm [TITLE...]                         remove a bookmark, or pick several with fzf

The words of TITLE are joined into one title, so it needs no quotes.
Inside Claude Code, use /my-csb add, which records the project directory even after a cd.
Every add and rm is logged to history.tsv next to bookmarks.tsv, so lines can be copied back from it.
EOF
}

function __csb_add() {
  local dir="" model="" effort="" date="" title file tmp line old
  local o_dir o_model o_effort o_date
  while [ $# -gt 0 ]; do
    case "$1" in
      --dir | --model | --effort | --date)
        if [ -z "${2:-}" ]; then
          echo "csb add: $1 needs a value." >&2
          return 2
        fi
        case "$1" in
          --dir) dir=$2 ;;
          --model) model=$2 ;;
          --effort) effort=$2 ;;
          --date) date=$2 ;;
        esac
        shift 2
        ;;
      --)
        shift
        break
        ;;
      -*)
        # A mistyped option would otherwise become part of the title.
        echo "csb add: unknown option: $1" >&2
        return 2
        ;;
      *) break ;;
    esac
  done
  # Joining the remaining words lets "csb add WF-3 foo/bar" work without quotes, like /rename.
  title="$*"
  if [ -z "$title" ]; then
    echo "csb add: pass the session title." >&2
    return 2
  fi
  if [[ $title == *$'\t'* ]]; then
    echo "csb add: the title cannot contain a tab." >&2
    return 2
  fi
  file=$(__csb_file)
  mkdir -p "$(dirname "$file")"
  touch "$file"
  old=$(__csb_select keep "$file" "$title")
  # An update should change only what was asked, not reset the start date or directory.
  IFS=$'\t' read -r _ o_dir o_model o_effort o_date <<<"$old"
  dir=${dir:-${o_dir:-$PWD}}
  model=${model:-${o_model:-opus}}
  effort=${effort:-${o_effort:-${CLAUDE_EFFORT:-xhigh}}}
  date=${date:-${o_date:-$(date +%F)}}
  dir=$(cd -- "$dir" && pwd) || return 1
  line=$(printf '%s\t%s\t%s\t%s\t%s' "$title" "$dir" "$model" "$effort" "$date")
  tmp=$(mktemp) || return 1
  __csb_select drop "$file" "$title" >"$tmp"
  printf '%s\n' "$line" >>"$tmp"
  command mv -- "$tmp" "$file" || return 1
  # Overwriting a title is logged as rm then add, so the overwritten values stay recoverable.
  printf '%s\n' "$old" | __csb_log rm
  printf '%s\n' "$line" | __csb_log add
  printf 'Bookmarked: %s (%s, %s, %s, started %s)\n' "$title" "$dir" "$model" "$effort" "$date"
}

# Titles are compared in bash, because macOS awk compares strings by locale collation.
function __csb_select() {
  local mode=$1 file=$2 line t hit
  shift 2
  while IFS= read -r line || [ -n "$line" ]; do
    [ -n "$line" ] || continue
    hit=0
    for t in "$@"; do
      [ "${line%%$'\t'*}" = "$t" ] && hit=1 && break
    done
    if { [ "$mode" = keep ] && [ $hit = 1 ]; } || { [ "$mode" = drop ] && [ $hit = 0 ]; }; then
      printf '%s\n' "$line"
    fi
  done <"$file"
}

function __csb_rm() {
  local file tmp t removed
  local -a titles=() missing=()
  file=$(__csb_file)
  if [ ! -s "$file" ]; then
    echo "No bookmarks." >&2
    return 1
  fi
  [ "${1:-}" = -- ] && shift
  if [ $# -gt 0 ]; then
    titles=("$*")
  elif [ -t 0 ]; then
    mapfile -t titles < <(__csb_table pick |
      fzf --reverse --multi --delimiter=$'\x1f' --with-nth='{1}' --accept-nth=2 --header-lines=1 \
        --header='Pick bookmarks to remove (Tab for multiple)' | cut -f 1)
    [ ${#titles[@]} -gt 0 ] || return 0
  else
    echo "csb rm: pass the title to remove." >&2
    return 1
  fi
  for t in "${titles[@]}"; do
    cut -f 1 "$file" | command grep -qxF -- "$t" || missing+=("$t")
  done
  if [ ${#missing[@]} -gt 0 ]; then
    printf 'Not bookmarked: %s\n' "${missing[@]}" >&2
    return 1
  fi
  removed=$(__csb_select keep "$file" "${titles[@]}")
  tmp=$(mktemp) || return 1
  __csb_select drop "$file" "${titles[@]}" >"$tmp"
  command mv -- "$tmp" "$file" || return 1
  printf '%s\n' "$removed" | __csb_log rm
  printf 'Removed: %s\n' "${titles[@]}"
}

# In the "pick" mode each row carries the raw line after a unit separator, so fzf can hand back
# the line itself instead of the padded display.
# Columns are padded by display width, because wide characters such as Japanese take two cells,
# and Perl knows each character's East Asian Width without extra tools.
# Only the last directory name is shown, because a full path gets cut off in a narrow terminal.
function __csb_table() {
  perl -CSDA -Mutf8 -e '
    my $mode = shift;
    my @data;
    while (my $l = <STDIN>) {
      chomp $l;
      next if $l eq "";
      my ($title, $dir, $model, $effort, $date) = split /\t/, $l, -1;
      (my $base = $dir // "") =~ s{.*/}{};
      push @data, [[$title, $date // "", $model // "", $effort // "", $base], $l];
    }
    # Newest topics first, as they are the most likely to be active; lines without a date go last.
    @data = sort {
      ($b->[0][1] ne "") <=> ($a->[0][1] ne "") || $b->[0][1] cmp $a->[0][1] || $a->[0][0] cmp $b->[0][0]
    } @data;
    my @rows = (["Title", "Started", "Model", "Effort", "Directory"], map { $_->[0] } @data);
    my @raw = ("", map { $_->[1] } @data);
    sub width { my $s = shift; my $wide = () = $s =~ /[\p{Ea=W}\p{Ea=F}]/g; length($s) + $wide }
    my @w;
    for my $r (@rows) {
      for my $i (0 .. $#$r) {
        my $x = width($r->[$i]);
        $w[$i] = $x if !defined $w[$i] || $x > $w[$i];
      }
    }
    sub cell { my ($r, $i) = @_; $r->[$i] . " " x ($w[$i] - width($r->[$i])) }
    if ($mode eq "box") {
      sub rule { my ($l, $m, $r) = @_; $l . join($m, map { "─" x ($_ + 2) } @w) . $r . "\n" }
      sub row { my $r = shift; "│" . join("│", map { " " . cell($r, $_) . " " } 0 .. $#w) . "│\n" }
      print rule("┌", "┬", "┐"), row(shift @rows), rule("├", "┼", "┤");
      print join(rule("├", "┼", "┤"), map { row($_) } @rows);
      print rule("└", "┴", "┘");
    } else {
      for my $i (0 .. $#rows) {
        print join("  ", map { cell($rows[$i], $_) } 0 .. $#w), "\x1f", $raw[$i], "\n";
      }
    }
  ' "$1" <"$(__csb_file)"
}

function __csb_ls() {
  if [ ! -s "$(__csb_file)" ]; then
    echo "No bookmarks. Add one with csb add."
    return 0
  fi
  __csb_table box
}

function __csb_open() {
  local picked title dir model effort
  if [ ! -t 0 ]; then
    echo "csb: run this from a terminal." >&2
    return 1
  fi
  if [ ! -s "$(__csb_file)" ]; then
    echo "No bookmarks. Add one with csb add."
    return 0
  fi
  picked=$(__csb_table pick |
    fzf --reverse --delimiter=$'\x1f' --with-nth='{1}' --accept-nth=2 --header-lines=1 \
      --header='Pick a session to resume') || return 0
  IFS=$'\t' read -r title dir model effort _ <<<"$picked"
  printf 'cd %q && claude --resume %q --model %q --effort %q\n' "$dir" "$title" "$model" "$effort"
  # Work often continues in that repository after Claude exits, so move the current shell there.
  cd -- "$dir" || return 1
  claude --resume "$title" --model "$model" --effort "$effort"
}

function claude-session-bookmark() {
  case "${1:-}" in
    "") __csb_open ;;
    ls) __csb_ls ;;
    add) shift; __csb_add "$@" ;;
    rm) shift; __csb_rm "$@" ;;
    -h | --help | help) __csb_help ;;
    *) echo "csb: unknown subcommand: $1" >&2; __csb_help >&2; return 2 ;;
  esac
}

alias csb=claude-session-bookmark
