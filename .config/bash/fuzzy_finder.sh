#!/bin/bash

function fzf_cd_directory() {
  local selected_dir
  selected_dir=$(fd --no-ignore --type d | fzf --reverse)

  if [ "$selected_dir" ]; then
    cd "$selected_dir" || return
  fi
}

function fzf_cd_repository() {
  local selected_dir
  selected_dir=$(ghq list --full-path | fzf --reverse)

  if [ -d "$selected_dir" ]; then
    cd "$selected_dir" || return 1
  fi
}

function fzf_cd_organization() {
  local selected_dir
  selected_dir=$(ghq list --full-path | sed 's|/[^/]*$||' | sort -u | fzf --reverse)

  if [ -d "$selected_dir" ]; then
    cd "$selected_dir" || return 1
  fi
}

function fzf_history_search() {
  local selected_command
  selected_command=$(history | sort -k1,1nr | perl -ne 'BEGIN { my @lines = (); } s/^\s*\d+\s*//; $in=$_; if (!(grep {$in eq $_} @lines)) { push(@lines, $in); print $in; }' | fzf --reverse --query "$READLINE_LINE")

  READLINE_LINE="$selected_command"
  READLINE_POINT=${#selected_command}
}
