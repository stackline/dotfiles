#!/bin/bash

# trouble shooting
#   chmod +x
#   chmod 744 ~/.claude/statusline.sh

# Read JSON input from stdin. The read builtin is used instead of cat
# because each spawned process costs about 7 ms per refresh.
IFS= read -r -d "" input

# Debug: dump JSON to file (enable to inspect rate_limits field names etc.)
# echo "$input" > /tmp/claude_statusline_debug.json

# Single jq call - one value per line (bash 3.2 compatible, no mapfile)
vals=()
while IFS= read -r line; do
  vals+=("$line")
done < <(jq -r '
  ((.model.display_name // "Unknown")
    | gsub("Claude "; "")
    | gsub(" \\(1M context\\)"; "[1m]")
    | gsub(" \\([^)]*\\)"; "")
    | ascii_downcase
    | gsub(" "; "")),
  (.effort.level // ""),
  (.workspace.current_dir // .cwd // "."),
  (.context_window.context_window_size // 1000000 | tostring),
  (.context_window.current_usage.input_tokens // 0 | tostring),
  (.context_window.current_usage.output_tokens // 0 | tostring),
  (.context_window.current_usage.cache_creation_input_tokens // 0 | tostring),
  (.context_window.current_usage.cache_read_input_tokens // 0 | tostring),
  (.rate_limits.five_hour.used_percentage // "null"),
  (.rate_limits.seven_day.used_percentage // "null"),
  (.session_name // "" | gsub("[\n\r]"; " ")
    | if length > 18 then .[0:15] + "..." else . end),
  (.session_name // "" | gsub("[\n\r]"; " ")),
  (.session_id // "")
' <<< "$input")

model_name="${vals[0]}"
effort_level="${vals[1]}"
cwd="${vals[2]}"
context_window_size="${vals[3]}"
current_input="${vals[4]}"
current_output="${vals[5]}"
current_cache_creation="${vals[6]}"
current_cache_read="${vals[7]}"
rate_5h="${vals[8]}"
rate_7d="${vals[9]}"
session_title="${vals[10]}"
session_title_full="${vals[11]}"
session_id="${vals[12]}"

repo_name="${cwd##*/}"  # ##*/ strips everything up to and including the last slash

# Branch: omitted for brevity (re-enable by uncommenting; adds ~2ms git subprocess)
# git_branch=$(git -C "$cwd" branch --show-current 2>/dev/null)
# [ -n "$git_branch" ] && repo_name="$repo_name ($git_branch)"

# Context total
current_total=$((current_input + current_output + current_cache_creation + current_cache_read))

# Token counts in the notation of Claude Desktop: 332k, 1M (bash integer division, no subprocess)
current_display="$(( current_total / 1000 ))k"
if (( context_window_size >= 1000000 && context_window_size % 1000000 == 0 )); then
  window_display="$(( context_window_size / 1000000 ))M"
else
  window_display="$(( context_window_size / 1000 ))k"
fi

# Percentage of the window filled by input and output together, rounded to the nearest
# integer. The input-only used_percentage from Claude Code lags by the last response's output.
if (( context_window_size > 0 )); then
  used_int=$(( (current_total * 100 + context_window_size / 2) / context_window_size ))
else
  used_int=0
fi
ctx_str="(${used_int}%)"

# Rate limits (show "?%" if unavailable e.g. startup or API key session)
if [ "$rate_5h" != "null" ]; then
  rate_5h_disp="${rate_5h%%.*}%"
else
  rate_5h_disp="?%"
fi
if [ "$rate_7d" != "null" ]; then
  rate_7d_disp="${rate_7d%%.*}%"
else
  rate_7d_disp="?%"
fi
rate_str=" | 5h:${rate_5h_disp}, 7d:${rate_7d_disp}"

# Session title, cut to 18 characters including the "..." (in the jq call above)
# (empty until Claude generates one, i.e. before the first turn)
if [ -n "$session_title" ]; then
  title_str="[${session_title}] "
else
  title_str=""
fi

# Rename the tmux window (or the Rex tab) to the session title, so that a list of
# several parallel Claude sessions is distinguishable at a glance.
# Set TMUX_RENAME=0 / REX_RENAME=0 to disable.
# The full title is set: tmux trims it in the window list (window-status-format in
# tmux.conf), and Rex fades out what does not fit in the tab.
#
# Renaming only when the title changed avoids a subprocess per refresh. The session id is
# part of the cached value so that a different session reusing the same pane id (e.g.
# after a server restart) still renames.
title_cache_path() { printf '%s/claude-title-%s' "${TMPDIR:-/tmp}" "$1"; }
title_changed() {  # usage: title_changed <cache key>
  local cached=""
  { IFS= read -r cached < "$(title_cache_path "$1")"; } 2>/dev/null
  [ "$cached" != "${session_id}	${session_title_full}" ]
}
title_save() {  # usage: title_save <cache key>
  printf '%s' "${session_id}	${session_title_full}" > "$(title_cache_path "$1")"
}

if [ -n "$session_title_full" ]; then
  # tmux: rename-window turns off automatic-rename for that window;
  # restore with `tmux set -w automatic-rename on`.
  if [ "${TMUX_RENAME:-1}" = "1" ] && [ -n "$TMUX" ] && [ -n "$TMUX_PANE" ]; then
    key="tmux-${TMUX_PANE#%}"
    if title_changed "$key" \
      && tmux rename-window -t "$TMUX_PANE" "$session_title_full" 2>/dev/null; then
      title_save "$key"
    fi
  # Rex: a renamed tab keeps its name when focus moves between panes;
  # reset it from the app (Rename Tab) to follow the focused pane again.
  elif [ "${REX_RENAME:-1}" = "1" ] && [ -n "$REX_BLOCK" ] && command -v rex >/dev/null; then
    key="rex-${REX_BLOCK}"
    if title_changed "$key"; then
      # The window (= tab) that holds this block, e.g. "window:01a2...".
      # --autostart=false: a status line refresh should never start a Rex server.
      rex_window=$(rex --autostart=false block inspect "$REX_BLOCK" --json 2>/dev/null \
        | jq -r '.block.window_id // empty' 2>/dev/null)
      if [ -n "$rex_window" ] \
        && rex --autostart=false window rename "$rex_window" "$session_title_full" >/dev/null 2>&1; then
        title_save "$key"
      fi
    fi
  fi
fi

printf "%s%s:%s @ %s | %s/%s %s%s" \
  "$title_str" \
  "$model_name" "$effort_level" "$repo_name" "$current_display" "$window_display" \
  "$ctx_str" "$rate_str"
