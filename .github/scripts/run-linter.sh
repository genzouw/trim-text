#!/usr/bin/env bash
# reviewdog に渡す linter を実行し、異常終了なら失敗する。
#
# lint.yml で linter を reviewdog へパイプすると、pipefail が無い bash -e では reviewdog の
# 終了コードだけが残り、linter の異常終了が成功に見える。そこで標準出力をファイルに受け、
# 終了コードと出力で判定してから、呼び出し元がそのファイルを reviewdog に渡す。
#
# Usage:
#   run-linter.sh <tool> <out> <command> [args...]
#
# Exit status:
#   0  linter が検査を終えた (指摘の有無は問わない。成否は reviewdog が決める)
#   1  linter が異常終了した
#   2  引数の指定が誤っている
set -euo pipefail

if [[ $# -lt 3 ]]; then
  echo "Usage: run-linter.sh <tool> <out> <command> [args...]" >&2
  exit 2
fi

tool="$1"
out="$2"
shift 2

# findings: 終了コード 1 を「指摘あり」と認めるために標準出力に必要な行。
#           空なら、終了コード 1 も異常終了とする。
# abort:    終了コードに関わらず、出力にあれば異常終了とする行。
findings=''
abort=''
case "${tool}" in
  shellcheck)
    findings='<error '
    ;;
  hadolint)
    # 読めないファイルがあると、指摘ありと同じ終了コード 1 で例外を出す。
    findings='^.+:[0-9]+ '
    abort='^hadolint: Uncaught exception'
    ;;
  actionlint)
    findings='^.+:[0-9]+:[0-9]+: '
    ;;
  editorconfig-checker)
    # 指摘の行には色のエスケープシーケンスが付くため、末尾の集計行で判定する。
    findings='[0-9]+ errors found'
    # .editorconfig を読み込めないと、検査せずに終了コード 0 を返す。
    abort='cannot load .+ as \.editorconfig'
    ;;
  yamllint)
    findings='^.+:[0-9]+:[0-9]+: \[error\] '
    abort='^Traceback \(most recent call last\):'
    ;;
  woke)
    # 指摘があっても終了コード 0 を返し、1 は設定の誤りなどの異常終了だけになる。
    ;;
  *)
    echo "未対応の linter です: ${tool}" >&2
    exit 2
    ;;
esac

err="${out}.err"
status=0
"$@" >"${out}" 2>"${err}" || status=$?
cat "${err}" >&2

failed=0
if [[ "${status}" -eq 1 ]]; then
  if [[ -z "${findings}" ]] || ! grep -qE -- "${findings}" "${out}"; then
    failed=1
  fi
elif [[ "${status}" -ne 0 ]]; then
  failed=1
fi
if [[ -n "${abort}" ]] && grep -qE -- "${abort}" "${out}" "${err}"; then
  failed=1
fi

if [[ "${failed}" -eq 0 ]]; then
  exit 0
fi

cat "${out}" >&2
{
  echo "## ${tool} が異常終了しました"
  echo
  echo "終了コード: ${status}"
  echo
  echo "出力の先頭:"
  echo
  echo '```text'
  head -n 20 "${err}"
  head -n 20 "${out}"
  echo '```'
} >>"${GITHUB_STEP_SUMMARY:-/dev/null}"
echo "::error::${tool} が異常終了しました（終了コード ${status}）"
exit 1
