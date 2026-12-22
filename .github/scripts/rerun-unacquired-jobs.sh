#!/usr/bin/env bash
# ランナーが割り当てられずに失敗した workflow run を、失敗したジョブだけ再実行する。
#
# GitHub-hosted ランナーが不足すると、ジョブはステップを 1 つも実行しないまま打ち切られ、
# 必須チェックが失敗のまま残る。この失敗はコードを直しても解消せず、再実行するしかない。
#
# 失敗したジョブのすべてが、ステップを 1 つも実行しておらず、「ランナーを割り当てられなかった」
# という注釈を持つときだけ再実行する。テストの失敗が 1 つでもあれば、再実行せずに終わる。
#
# 再実行は同じ concurrency グループに入り、進行中の新しい実行を取り消す。そのため、
# 同じブランチ・同じイベントにより新しい実行があるときは再実行しない。
#
# GITHUB_TOKEN による再実行の完了で workflow_run が再び起動するかは、GitHub のドキュメントに
# 記載が無い。起動に頼らず、このスクリプトが完了を待って次の再実行を判断する。
#
# 使い方: rerun-unacquired-jobs.sh <run id>
# 環境変数:
#   GH_REPO       対象リポジトリ (owner/name)
#   MAX_RERUNS    再実行の上限回数 (既定 3)
#   POLL_SECONDS  完了を確かめる間隔の秒数 (既定 30)
# 終了コード: 0 = 再実行で成功した、または再実行の対象でない / 1 = 上限まで再実行しても失敗、または API の失敗
#             2 = 引数や環境変数の誤り
set -euo pipefail

RUN_ID="${1:-}"
MAX_RERUNS="${MAX_RERUNS:-3}"
POLL_SECONDS="${POLL_SECONDS:-30}"
UNACQUIRED_MESSAGE="The job was not acquired by Runner"

if ! [[ "${RUN_ID}" =~ ^[0-9]+$ ]]; then
  echo "::error::run id が不正です: '${RUN_ID}'" >&2
  exit 2
fi
if ! [[ "${MAX_RERUNS}" =~ ^[1-9][0-9]*$ && "${POLL_SECONDS}" =~ ^[0-9]+$ ]]; then
  echo "::error::MAX_RERUNS または POLL_SECONDS が不正です" >&2
  exit 2
fi
if [[ -z "${GH_REPO:-}" ]]; then
  echo "::error::GH_REPO がありません" >&2
  exit 2
fi

# 読み取りだけを再試行する。gh api は HTTP エラーの本文も標準出力へ出すため、成功時だけ出力する。
api_get() { # <path>
  local out i
  for i in 1 2 3; do
    if out="$(gh api "$1")"; then
      printf '%s\n' "${out}"
      return 0
    fi
    if [[ "${i}" -lt 3 ]]; then
      sleep "${POLL_SECONDS}"
    fi
  done
  echo "::error::GitHub API の読み取りに失敗しました: $1" >&2
  return 1
}

finish() { # <終了コード> <メッセージ>
  if [[ "$1" -ne 0 ]]; then
    echo "::error::$2"
  else
    echo "$2"
  fi
  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    printf '%s\n\n- 対象: https://github.com/%s/actions/runs/%s\n' \
      "$2" "${GH_REPO}" "${RUN_ID}" >>"${GITHUB_STEP_SUMMARY}"
  fi
  exit "$1"
}

reruns=0
min_attempt=1
while :; do
  # 再実行の直後は前の試行の状態が返ることがあるため、試行番号が進むまで待つ。
  while :; do
    run="$(api_get "repos/${GH_REPO}/actions/runs/${RUN_ID}")"
    state="$(jq -r --argjson min "${min_attempt}" \
      'if .run_attempt >= $min and .status == "completed" then "completed" else "waiting" end' <<<"${run}")"
    [[ "${state}" == completed ]] && break
    sleep "${POLL_SECONDS}"
  done

  conclusion="$(jq -r '.conclusion' <<<"${run}")"
  attempt="$(jq -r '.run_attempt' <<<"${run}")"
  echo "試行 ${attempt}: ${conclusion}"
  if [[ "${conclusion}" == success ]]; then
    finish 0 "実行は成功しています (再実行 ${reruns} 回)。"
  elif [[ "${conclusion}" != failure ]]; then
    finish 0 "結論が ${conclusion} のため、再実行しません。"
  fi

  jobs="$(api_get "repos/${GH_REPO}/actions/runs/${RUN_ID}/jobs?filter=latest&per_page=100")"
  failed_jobs="$(jq '[.jobs[]
    | select(.conclusion != "success" and .conclusion != "skipped" and .conclusion != "neutral")]' <<<"${jobs}")"
  failed_ids="$(jq -r '.[].id' <<<"${failed_jobs}")"
  if [[ -z "${failed_ids}" ]]; then
    finish 0 "失敗したジョブが無いため、再実行しません。"
  fi
  # 注釈はジョブのログ出力 (::error::) からも作られるため、文言だけでは未割り当てと判定できない。
  started="$(jq -r 'any(.[]; (.steps | length) > 0)' <<<"${failed_jobs}")"
  if [[ "${started}" == true ]]; then
    finish 0 "ステップを実行したジョブが失敗しているため、再実行しません。"
  fi
  while IFS= read -r job_id; do
    annotations="$(api_get "repos/${GH_REPO}/check-runs/${job_id}/annotations?per_page=100")"
    unacquired="$(jq -r --arg m "${UNACQUIRED_MESSAGE}" \
      'any(.[]; .message | startswith($m))' <<<"${annotations}")"
    if [[ "${unacquired}" != true ]]; then
      finish 0 "ランナーの未割り当て以外で失敗したジョブ (${job_id}) があるため、再実行しません。"
    fi
  done <<<"${failed_ids}"

  if [[ "${reruns}" -ge "${MAX_RERUNS}" ]]; then
    finish 1 "${reruns} 回再実行しましたが、ランナーが割り当てられませんでした。時間を置いて手動で再実行してください。"
  fi

  # ブランチ名は fork と重なりうるため、head のリポジトリも一致する実行だけを比べる。
  query="$(jq -r '"branch=\(.head_branch | @uri)&event=\(.event | @uri)&per_page=100"' <<<"${run}")"
  workflow_id="$(jq -r '.workflow_id' <<<"${run}")"
  runs="$(api_get "repos/${GH_REPO}/actions/workflows/${workflow_id}/runs?${query}")"
  newer="$(jq -r --argjson run "${run}" 'any(.workflow_runs[];
    .head_repository.id == $run.head_repository.id and .id > $run.id)' <<<"${runs}")"
  if [[ "${newer}" == true ]]; then
    finish 0 "同じブランチに新しい実行があるため、再実行しません。"
  fi

  # 再実行の要求は、失敗しても受け付けられている可能性があるため繰り返さない。
  gh api --method POST "repos/${GH_REPO}/actions/runs/${RUN_ID}/rerun-failed-jobs" >/dev/null
  reruns=$((reruns + 1))
  min_attempt=$((attempt + 1))
  echo "ランナーが割り当てられなかったジョブを再実行しました (${reruns}/${MAX_RERUNS})"
done
