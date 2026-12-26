#!/usr/bin/env bash

# adapted from to https://github.com/jj-vcs/jj/discussions/9344#discussion-9921003

usage_text="Usage: $0 [OPTION...]
Upload changes up to REVSET to remote TOPIC via AGit-Flow.

  -r, --revision=REVSET       set revision to submit
      --remote=REMOTE         set remote to push to
  -b, --remote-branch=BRANCH  set remote branch target
  -d, --draft                 create pull request as draft
  -t, --title=TITLE           set pull request title
  -e, --compose-description   set pull request description by opening editor
      --topic=TOPIC           set pull request topic
      --no-force-push         don’t force push to the remote
  -n, --dry-run               only display what will change on the remote

      --ignore-working-copy   don’t snapshot the working copy, and don’t
                              update it

      --help                  show this help message

REVSET always needs to be provided.

If no REMOTE is explicitly provided, the configuration value
‘agit.default-remote-branch’ is used if defined.

If no BRANCH is explicitly provided, the configuration value
‘agit.default-remote’ is used if defined.

If no TOPIC is explicitly provided, the 'agit_push_topic'
template alias is used.

For more information about the AGit-Flow protocol, see
<https://forgejo.org/docs/latest/user/agit-support/>."


log() {
  echo "+ ${*@Q}" >&2
  "${@}"
}

usage() {
  echo "$usage_text" >&2
}

pn="$0"
short_err() {
  if [[ "$1" != "" ]]; then
    printf '%s: %s\n' "${pn}" "$1"
  fi
  printf 'Try '\''%s --help'\'' for more information.\n' "${pn}" >&2
  exit 64
}

TEMP="$(getopt -o r:b:dt:en -l revision:,remote:,remote-branch:,draft,title:,compose-description,topic:,no-force-push,dry-run,ignore-working-copy,help -n "$0" -- "${@}")"

# shellcheck disable=SC2181
if (( $? )); then
  short_err
fi

eval set -- "${TEMP}"
unset TEMP

revision=''
method='for'
draft=0
remote=''
remote_branch=''
title=''
compose_description=0
description=''
topic=''
force_push=1
dry_run=0
ignore_working_copy=0

templates=(
  "PULL_REQUEST_TEMPLATE.md"
  "pull_request_template.md"
)

while true; do
  case "$1" in
    -r | --revision) revision="$2"; shift;;
    -d | --draft) draft=1; method=draft;;
    --remote) remote="$2"; shift;;
    -b | --remote-branch) remote_branch="$2"; shift;;
    -t | --title) title="$2"; shift;;
    -e | --compose-description) compose_description=1;;
    --topic) topic="$2"; shift;;
    --no-force-push) force_push=0;;
    -n | --dry-run) dry_run=1;;
    --ignore-working-copy) ignore_working_copy=1;;
    --help) usage; exit 0;;
    --) shift; break;;
    *) break;;
  esac
  shift
done

set -e

if [[ "${revision}" == "" ]]; then
  usage
  short_err "Revision must be specified"
fi

jj_args=(--repository="${JJ_WORKSPACE_ROOT}")

if (( ! ignore_working_copy )); then
  jj "${jj_args[@]}" util snapshot
fi

jj_args+=(--ignore-working-copy)

if [[ "${topic}" == "" ]]; then
    topic="$(jj "${jj_args[@]}" show "${revision}" -T agit_push_topic --no-patch)"
fi

if (( compose_description )); then
  desc_dir="/tmp/jj-agit-${topic}"
  mkdir -p "${desc_dir}"
  desc_file="${desc_dir}/description.txt"
  if [ ! -f "${desc_file}" ] || [ ! -s "${desc_file}" ]; then
    jj "${jj_args[@]}" show "${revision}" -T "description" --no-patch | tail -n +3 >> "${desc_file}"
    for name in "${templates[@]}"; do
      if template="$(jj "${jj_args[@]}" file show -r 'trunk()' ".forgejo/${name}" 2> /dev/null)"; then
        printf '\n\n%s' "${template}" >> "${desc_file}"
        break
      fi
    done
  fi
  "${EDITOR:-vim}" "${desc_file}"
  [ -s "${desc_file}" ] || short_err "empty description at ${desc_file}, aborting"
  echo " :: Your composed PR description is additionally saved at ${desc_file}."
  description="{base64}$(base64 -w0 "${desc_file}")"
fi


if [[ "${remote}" == "" ]]; then
  if ! remote="$(jj config get agit.default-remote 2> /dev/null)"; then
    short_err '--remote or agit.default-remote required'
  fi
fi

if [[ "${remote_branch}" == "" ]]; then
  if ! remote_branch="$(jj config get agit.default-remote-branch 2> /dev/null)"; then
    short_err '--remote-branch or agit.default-remote-branch required'
  fi
fi

git_ref="$(jj "${jj_args[@]}" show "${revision}" -T commit_id --no-patch)"

git_root="$(jj "${jj_args[@]}" git root)"

git_args=(
  --git-dir="${git_root}"
  push "${remote}" "${git_ref}:refs/${method}/${remote_branch}"
  -o topic="${topic}")


if (( draft )); then
  if [[ "${title}" == "" ]]; then
    title="$(jj show "${revision}" -T description.first_line\(\) --no-patch)"
  fi
  if [ -z "$title" ]; then
    short_err "draft requires a title!"
  fi
  title="WIP: ${title}"
fi

if [[ "${title}" != "" ]]; then
  git_args+=(-o title="${title}")
fi

if [[ "${description}" != "" ]]; then
  git_args+=(-o description="${description}")
fi

if (( force_push )); then
  git_args+=(-o force-push=true)
fi

if (( dry_run )); then
  git_args+=(--dry-run)
fi

log git "${git_args[@]}"
