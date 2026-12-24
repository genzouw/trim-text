#!/usr/bin/env bats

# .github/scripts/run-linter.sh に対するテスト。
# linter の代わりに、指定した出力と終了コードを返すコマンドを渡して判定を検証する。
# 出力の形は、各 linter を実行して確かめたものに合わせている。

setup() {
  SCRIPT="${BATS_TEST_DIRNAME}/../.github/scripts/run-linter.sh"
  OUT="${BATS_TEST_TMPDIR}/out"
  export GITHUB_STEP_SUMMARY="${BATS_TEST_TMPDIR}/summary"
}

# run_linter <tool> <終了コード> <標準出力> [標準エラー]
run_linter() {
  run bash "${SCRIPT}" "$1" "${OUT}" bash -c \
    'printf "%s\n" "$2"; printf "%s\n" "$3" >&2; exit "$1"' _ "$2" "$3" "${4:-}"
}

@test "指摘なし (終了コード 0) はどの linter も成功する" {
  for tool in shellcheck hadolint actionlint editorconfig-checker yamllint woke; do
    run_linter "${tool}" 0 ''
    [ "${status}" -eq 0 ]
  done
}

@test "指摘あり (終了コード 1 と指摘の行) は成功し、標準出力だけをファイルに残す" {
  local -a cases=(
    "shellcheck|<error line='2' column='6' />"
    'hadolint|Dockerfile:1 DL3006 warning: Always tag'
    'actionlint|a.yml:2:8: "runs-on" section is missing [syntax-check]'
    'editorconfig-checker|1 errors found'
    'yamllint|./a.yaml:2:1: [error] duplication of key'
  )
  for c in "${cases[@]}"; do
    run_linter "${c%%|*}" 1 "${c#*|}" 'note'
    [ "${status}" -eq 0 ]
    [ "$(cat "${OUT}")" = "${c#*|}" ]
  done
}

@test "終了コード 1 でも指摘の行が無ければ失敗する" {
  for tool in shellcheck hadolint actionlint editorconfig-checker yamllint woke; do
    run_linter "${tool}" 1 '' 'boom'
    [ "${status}" -eq 1 ]
    [[ "${output}" == *"::error::${tool} が異常終了しました"* ]]
  done
}

@test "指摘の行があっても終了コードが 2 以上なら失敗する" {
  for code in 2 3 127 137 255; do
    run_linter shellcheck "${code}" "<error line='1' />"
    [ "${status}" -eq 1 ]
  done
  grep -q '終了コード: 255' "${GITHUB_STEP_SUMMARY}"
}

@test "woke は指摘の出力があっても終了コード 1 なら失敗する" {
  run_linter woke 1 '<error column="4" line="1" />'
  [ "${status}" -eq 1 ]
}

@test "hadolint の例外は指摘の行があっても失敗する" {
  run_linter hadolint 1 'Dockerfile:1 DL3006 warning' 'hadolint: Uncaught exception IOException:'
  [ "${status}" -eq 1 ]
}

@test "editorconfig-checker が .editorconfig を読めなければ終了コード 0 でも失敗する" {
  run_linter editorconfig-checker 0 'cannot load a.txt as .editorconfig: unclosed section'
  [ "${status}" -eq 1 ]
}

@test "yamllint の例外は指摘の行があっても失敗する" {
  run_linter yamllint 1 'a.yaml:2:1: [error] x' 'Traceback (most recent call last):'
  [ "${status}" -eq 1 ]
}

@test "未対応の linter 名は終了コード 2 にする" {
  run_linter unknown 0 ''
  [ "${status}" -eq 2 ]
}
