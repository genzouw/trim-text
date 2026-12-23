#!/usr/bin/env bats

# .github/scripts/rerun-unacquired-jobs.sh に対するテスト。
# gh を偽のコマンドに差し替え、試行ごとの API の応答に対する再実行の回数と終了コードを検証する。

setup() {
  SCRIPT="${BATS_TEST_DIRNAME}/../.github/scripts/rerun-unacquired-jobs.sh"
  export FAKE="${BATS_TEST_TMPDIR}/fake"
  mkdir -p "${FAKE}/bin"
  echo 1 >"${FAKE}/attempt"
  : >"${FAKE}/posts"
  echo '{"workflow_runs":[{"id":100,"head_repository":{"id":1}}]}' >"${FAKE}/runs.json"

  # 応答は <種類>.<試行番号>.json から返す。POST を受けると試行番号を進める。
  cat >"${FAKE}/bin/gh" <<'GH'
#!/usr/bin/env bash
set -euo pipefail
n="$(cat "${FAKE}/attempt")"
case "$*" in
  "api --method POST repos/o/r/actions/runs/100/rerun-failed-jobs")
    echo "$*" >>"${FAKE}/posts"
    [ ! -e "${FAKE}/post-fails" ] || exit 1
    echo $((n + 1)) >"${FAKE}/attempt"
    ;;
  "api repos/o/r/actions/runs/100")
    if [ -e "${FAKE}/get-fails-once" ]; then
      rm "${FAKE}/get-fails-once"
      echo '{"message":"Server Error"}'
      exit 1
    fi
    # 再実行の直後に 1 回だけ、前の試行の状態を返す。
    if [ "${n}" -gt 1 ] && [ ! -e "${FAKE}/stale.${n}" ]; then
      : >"${FAKE}/stale.${n}"
      n=$((n - 1))
    fi
    cat "${FAKE}/run.${n}.json"
    ;;
  "api repos/o/r/actions/runs/100/jobs?filter=latest&per_page=100") cat "${FAKE}/jobs.${n}.json" ;;
  "api repos/o/r/check-runs/11/annotations?per_page=100") cat "${FAKE}/ann11.${n}.json" ;;
  "api repos/o/r/check-runs/12/annotations?per_page=100") cat "${FAKE}/ann12.${n}.json" ;;
  "api repos/o/r/actions/workflows/9/runs?branch=feat%2Fx&event=pull_request&per_page=100") cat "${FAKE}/runs.json" ;;
  *)
    echo "想定外の呼び出し: $*" >&2
    exit 99
    ;;
esac
GH
  chmod +x "${FAKE}/bin/gh"
  export PATH="${FAKE}/bin:${PATH}" GH_REPO=o/r POLL_SECONDS=0 MAX_RERUNS=3
  unset GITHUB_STEP_SUMMARY
}

# 試行 1 回分の応答を作る。
attempt() { # <試行番号> <run の結論> <ubuntu の結論> <macos の結論> <macos の注釈>
  cat >"${FAKE}/run.$1.json" <<JSON
{"id":100,"run_attempt":$1,"status":"completed","conclusion":"$2","workflow_id":9,
  "event":"pull_request","head_branch":"feat/x","head_repository":{"id":1}}
JSON
  cat >"${FAKE}/jobs.$1.json" <<JSON
{"jobs":[{"id":11,"conclusion":"$3"},{"id":12,"conclusion":"$4"}]}
JSON
  echo '[{"message":"Process completed with exit code 1."}]' >"${FAKE}/ann11.$1.json"
  printf '[{"message":"%s"},{"message":"Due to capacity constraints"}]\n' "$5" >"${FAKE}/ann12.$1.json"
}

UNACQUIRED="The job was not acquired by Runner of type hosted even after multiple attempts"

posts() { wc -l <"${FAKE}/posts" | tr -d ' '; }

@test "未割り当てだけの失敗は再実行し、成功したら終わる" {
  attempt 1 failure success cancelled "${UNACQUIRED}"
  attempt 2 success success success ""
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 1 ]
  [[ "${output}" == *"実行は成功しています (再実行 1 回)"* ]]
}

@test "未割り当てが続いたら上限の回数だけ再実行して失敗する" {
  for n in 1 2 3 4; do
    attempt "${n}" failure success cancelled "${UNACQUIRED}"
  done
  run "${SCRIPT}" 100
  [ "${status}" -eq 1 ]
  [ "$(posts)" -eq 3 ]
  [[ "${output}" == *"::error::3 回再実行しましたが"* ]]
}

@test "テストの失敗は再実行しない" {
  attempt 1 failure success failure "Process completed with exit code 1."
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 0 ]
  [[ "${output}" == *"ランナーの未割り当て以外で失敗"* ]]
}

@test "未割り当てとテストの失敗が混ざっていれば再実行しない" {
  attempt 1 failure failure cancelled "${UNACQUIRED}"
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 0 ]
}

@test "ステップを実行したジョブの失敗は、未割り当ての文言の注釈があっても再実行しない" {
  attempt 1 failure success failure "${UNACQUIRED}"
  attempt 2 success success success ""
  cat >"${FAKE}/jobs.1.json" <<'JSON'
{"jobs":[{"id":11,"conclusion":"success","steps":[{"number":1}]},{"id":12,"conclusion":"failure","steps":[{"number":1}]}]}
JSON
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 0 ]
  [[ "${output}" == *"ステップを実行したジョブが失敗"* ]]
}

@test "成功したジョブのステップは、未割り当ての判定に影響しない" {
  attempt 1 failure success cancelled "${UNACQUIRED}"
  attempt 2 success success success ""
  cat >"${FAKE}/jobs.1.json" <<'JSON'
{"jobs":[{"id":11,"conclusion":"success","steps":[{"number":1}]},{"id":12,"conclusion":"cancelled","steps":[]}]}
JSON
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 1 ]
}

@test "再実行でテストが失敗したら、そこで止まる" {
  attempt 1 failure success cancelled "${UNACQUIRED}"
  attempt 2 failure success failure "Process completed with exit code 1."
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 1 ]
}

@test "後続の実行に取り消された実行は再実行しない" {
  attempt 1 cancelled success cancelled "${UNACQUIRED}"
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 0 ]
}

@test "同じブランチに新しい実行があれば再実行しない" {
  attempt 1 failure success cancelled "${UNACQUIRED}"
  echo '{"workflow_runs":[{"id":101,"head_repository":{"id":1}},{"id":100,"head_repository":{"id":1}}]}' >"${FAKE}/runs.json"
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 0 ]
  [[ "${output}" == *"新しい実行がある"* ]]
}

@test "同名ブランチでも別のリポジトリの新しい実行は無視する" {
  attempt 1 failure success cancelled "${UNACQUIRED}"
  attempt 2 success success success ""
  echo '{"workflow_runs":[{"id":101,"head_repository":{"id":2}},{"id":100,"head_repository":{"id":1}}]}' >"${FAKE}/runs.json"
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [ "$(posts)" -eq 1 ]
}

@test "読み取りの一時的な失敗は再試行する" {
  attempt 1 success success success ""
  : >"${FAKE}/get-fails-once"
  run "${SCRIPT}" 100
  [ "${status}" -eq 0 ]
  [[ "${output}" == *"実行は成功しています"* ]]
}

@test "再実行の要求が失敗したら、繰り返さずに失敗する" {
  attempt 1 failure success cancelled "${UNACQUIRED}"
  : >"${FAKE}/post-fails"
  run "${SCRIPT}" 100
  [ "${status}" -eq 1 ]
  [ "$(posts)" -eq 1 ]
}

@test "run id が数字でなければ終了コード 2 で失敗する" {
  run "${SCRIPT}" "abc"
  [ "${status}" -eq 2 ]
  run "${SCRIPT}"
  [ "${status}" -eq 2 ]
}
