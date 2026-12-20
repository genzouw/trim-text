#!/usr/bin/env bats

# tt スクリプトに対する境界値・ランダム入力テスト。
# Scorecard の fuzzing チェックは bash を直接サポートしないが、
# 想定外入力に対するクラッシュ・コマンドインジェクションを早期検知する。

setup() {
  TT="${BATS_TEST_DIRNAME}/../tt"
}

# ---------- 正常系（仕様の代表例）----------

@test "no options: stdin is passed through unchanged" {
  run bash -c "printf '1****\n*2***\n**3**\n***4*\n****5\n' | '${TT}'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf '1****\n*2***\n**3**\n***4*\n****5')" ]
}

@test "-t1 -b1 -l1 -r1 trims one char/line from each side" {
  run bash -c "printf '1****\n*2***\n**3**\n***4*\n****5\n' | '${TT}' -t1 -b1 -l1 -r1"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf '2**\n*3*\n**4')" ]
}

# bats は PATH 先頭の bash で tt を動かすため、macOS 標準の bash 3.2 でしか起きない失敗を見逃す。
# /bin/bash を明示して、空配列の展開が nounset で異常終了しないことを確かめる。
@test "tt runs under /bin/bash without options (bash 3.2 compatible)" {
  [ -x /bin/bash ] || skip "/bin/bash がありません"
  run /bin/bash -c "printf 'a\nb\nc\n' | /bin/bash '${TT}'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'a\nb\nc')" ]
}

@test "-t0 -b0 -l0 -r0 is identity" {
  run bash -c "printf 'a\nb\nc\n' | '${TT}' -t0 -b0 -l0 -r0"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'a\nb\nc')" ]
}

# ---------- 境界値 ----------

@test "trimming more lines than available produces empty output" {
  run bash -c "printf 'a\nb\n' | '${TT}' -t10"
  [ "${status}" -eq 0 ]
  [ -z "${output}" ]
}

@test "trimming more columns than available produces blank lines" {
  # 出力の改行を | に置き換え、各行の内容と行数をまとめて比べる（$output は末尾の改行を落とすため）。
  # ASCII の行と非 ASCII の行（あい）は切り出す経路が異なるため、両方を入れる。
  # あい は 2 文字のため、-l3・-r3 で行の文字数を超える
  for opt in -l3 -l100 -l99999999999999999999 -r3 -r100 -r99999999999999999999; do
    run bash -c "set -o pipefail; printf 'abc\nde\nあい\n' | '${TT}' ${opt} | tr '\n' '|'"
    [ "${status}" -eq 0 ]
    [ "${output}" = "|||" ]
  done
}

@test "-l and -r whose sum reaches the line length produce a blank line" {
  run bash -c "set -o pipefail; printf 'abcd\nabcdef\n' | '${TT}' -l2 -r3 | tr '\n' '|'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "|c|" ]
}

@test "-l and -r of 256 or more trim long lines" {
  # 列の削除を sed の正規表現の繰り返しに戻すと落ちるよう、BusyBox sed の上限 255 と GNU sed の上限 32767 の両方を超える値で確かめる
  run bash -c "set -o pipefail; printf '%040000d\n' 0 | tr 0 x | '${TT}' -l33000 -r300 | tr '\n' '|'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf '%06700d|' 0 | tr 0 x)" ]
  # マルチバイト文字の行でも同じく削る（300 個の あ、い、300 個の う から い だけが残る）
  run bash -c "set -o pipefail; { printf '%0300d' 0 | sed 's/0/あ/g'; printf 'い'; printf '%0300d\n' 0 | sed 's/0/う/g'; } | '${TT}' -l300 -r300"
  [ "${status}" -eq 0 ]
  [ "${output}" = "い" ]
}

@test "leading-zero numeric -l and -r are treated as decimal" {
  run bash -c "printf '0123456789\n' | '${TT}' -l08 -r01"
  [ "${status}" -eq 0 ]
  [ "${output}" = "8" ]
}

@test "-l and -r count multibyte characters, not bytes" {
  run bash -c "printf 'あいうえお\n' | '${TT}' -l1 -r1"
  [ "${status}" -eq 0 ]
  [ "${output}" = "いうえ" ]
}

@test "-l and -r treat input as UTF-8 even in the C locale" {
  # 1〜4 バイトの文字を混ぜ、ロケールに関係なく UTF-8 の 1 文字ずつ削ることを確かめる。
  # バイト単位で削ると、é と 😀 の途中のバイトが残る
  run env LC_ALL=C bash -c "printf 'aé€😀z\n' | '${TT}' -l2 -r2"
  [ "${status}" -eq 0 ]
  [ "${output}" = "€" ]
}

@test "continuation bytes at the start of a line count as one character" {
  # UTF-8 として不正な行でも、行の長さ以上を指定すれば空行になる
  run bash -c "set -o pipefail; printf '\200\200ab\n' | '${TT}' -l1 | tr '\n' '|'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "ab|" ]
  run bash -c "set -o pipefail; printf '\200\200ab\n' | '${TT}' -l3 | tr '\n' '|'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "|" ]
}

@test "CR of CRLF line endings counts as one character" {
  # 行の区切りは LF だけで、CR は行の内容の 1 文字として数える。CR を R、LF を | に置き換えて比べる
  run bash -c "set -o pipefail; printf 'abc\r\n' | '${TT}' -r0 | tr '\r\n' 'R|'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "abcR|" ]
  run bash -c "set -o pipefail; printf 'abc\r\n' | '${TT}' -r1 | tr '\r\n' 'R|'"
  [ "${status}" -eq 0 ]
  [ "${output}" = "abc|" ]
}

@test "empty stdin yields empty output" {
  run bash -c ": | '${TT}' -t1 -b1 -l1 -r1"
  [ "${status}" -eq 0 ]
  [ -z "${output}" ]
}

@test "-b equal to or greater than the line count produces empty output" {
  # 空行だけの出力も検出できるよう、出力のバイト数で確かめる
  for b in 3 4 100 99999999999999999999; do
    run bash -c "set -o pipefail; printf 'a\nb\nc\n' | '${TT}' -b${b} | wc -c | tr -d ' '"
    [ "${status}" -eq 0 ]
    [ "${output}" = "0" ]
  done
}

@test "-b drops only the last N lines and keeps the order" {
  # 保持する N 行を何周も入れ替えさせ、出力の順序が崩れないことを確かめる
  run bash -c "printf '%s\n' {1..10} | '${TT}' -b3"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf '%s\n' {1..7})" ]
}

@test "leading-zero numeric -b is treated as decimal" {
  # -v で渡した 08 を文字列として比較すると、1 行目から NR > n が真になり結果が変わる
  run bash -c "printf '%s\n' {1..12} | '${TT}' -b08"
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf '%s\n' {1..4})" ]
}

# ---------- 逐次出力 ----------

# 10 万行を書き込んだ後も tt の標準入力を閉じずにおき、その間に出力された先頭行を表示する。
# 10 秒待っても出力が無ければ空行を表示する。
# 行数は、sed・tail・awk が出力を溜めるバッファとパイプの容量より十分に大きくしている。
first_line_before_stdin_closes() {
  local hold="${BATS_TEST_TMPDIR}/hold"
  local out="${BATS_TEST_TMPDIR}/out"
  local first_line
  mkfifo "${hold}"
  # cat が FIFO を読んでいる間は、tt の標準入力が閉じない
  {
    seq 1 100000
    cat "${hold}"
  } | "${TT}" "$@" >"${out}" &
  # FIFO の書き込み側を開く。cat が読み取り側を開く（seq が書き終わる）まで、ここで待つ
  exec 4>"${hold}"
  for _ in $(seq 1 50); do
    [ -s "${out}" ] && break
    sleep 0.2
  done
  first_line="$(head -n 1 "${out}")"
  # 書き込み側を閉じると cat が終わり、tt の標準入力が閉じる
  exec 4>&-
  wait
  printf '%s\n' "${first_line}"
}

@test "no options: output starts before stdin is closed" {
  # 入力の終わりを待ってから出力する実装では、先頭行が届かずに失敗する
  run first_line_before_stdin_closes
  [ "${status}" -eq 0 ]
  [ "${output}" = "1" ]
}

@test "-b1: output starts before stdin is closed" {
  run first_line_before_stdin_closes -b1
  [ "${status}" -eq 0 ]
  [ "${output}" = "1" ]
}

# 入力を閉じずに ${1} 行（1 行ずつ番号を付けた "line1"〜）だけ書き込み、その間に出力された内容を表示する。
# 10 秒待っても出力が無ければ空を表示する。
# 少ない行数では、sed・tail・awk のバッファは埋まらない。1 行ごとに出力しない実装では、
# 入力を閉じるまで何も出ず、このテストは失敗する。
output_before_stdin_closes() {
  local count="${1}"
  shift
  local hold="${BATS_TEST_TMPDIR}/hold-small"
  local out="${BATS_TEST_TMPDIR}/out-small"
  local snapshot
  mkfifo "${hold}"
  {
    for i in $(seq 1 "${count}"); do
      echo "line${i}"
    done
    cat "${hold}"
  } | "${TT}" "$@" >"${out}" &
  exec 5>"${hold}"
  for _ in $(seq 1 50); do
    [ -s "${out}" ] && break
    sleep 0.2
  done
  snapshot="$(cat "${out}")"
  exec 5>&-
  wait
  printf '%s\n' "${snapshot}"
}

@test "no options: a line is output without waiting for the next line" {
  run output_before_stdin_closes 2
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'line1\nline2')" ]
}

@test "-t1: lines after the skipped line are output without waiting for stdin to close" {
  run output_before_stdin_closes 3 -t1
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'line2\nline3')" ]
}

@test "-b1: lines before the held last line are output without waiting for stdin to close" {
  run output_before_stdin_closes 3 -b1
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'line1\nline2')" ]
}

@test "-l2: trimmed lines are output without waiting for stdin to close" {
  run output_before_stdin_closes 2 -l2
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'ne1\nne2')" ]
}

@test "-r2: trimmed lines are output without waiting for stdin to close" {
  run output_before_stdin_closes 2 -r2
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'lin\nlin')" ]
}

@test "-t1 -b1 -l1 -r1: lines are output without waiting for stdin to close" {
  run output_before_stdin_closes 4 -t1 -b1 -l1 -r1
  [ "${status}" -eq 0 ]
  [ "${output}" = "$(printf 'ine\nine')" ] # typos:ignore
}

# ---------- 不正入力（コマンドインジェクション耐性）----------

@test "non-numeric -t is rejected" {
  run bash -c "printf 'x\n' | '${TT}' -tabc"
  [ "${status}" -ne 0 ]
  [[ "${output}" == *"must be a non-negative integer"* ]]
}

@test "negative -b is rejected" {
  run bash -c "printf 'x\n' | '${TT}' -b-3"
  [ "${status}" -ne 0 ]
  [[ "${output}" == *"must be a non-negative integer"* ]]
}

@test "shell metacharacter in -l is rejected (injection guard)" {
  # 検証が効かないと、数値でない値が awk の -v へそのまま渡る
  run bash -c "printf 'x\n' | '${TT}' '-l;id'"
  [ "${status}" -ne 0 ]
  [[ "${output}" == *"must be a non-negative integer"* ]]
}

@test "backtick in -r is rejected (injection guard)" {
  run bash -c "printf 'x\n' | '${TT}' '-r\`id\`'"
  [ "${status}" -ne 0 ]
  [[ "${output}" == *"must be a non-negative integer"* ]]
}

@test "leading-zero numeric -t is treated as decimal (no octal interpretation)" {
  # 08 は 8 進数では不正だが tail/awk へは 10 進数として渡る必要がある
  run bash -c "printf '%s\n' {1..20} | '${TT}' -t08"
  [ "${status}" -eq 0 ]
  # 先頭 8 行スキップ → 9..20 (12 行) が出力される
  line_count=$(printf '%s\n' "${output}" | wc -l | tr -d ' ')
  [ "${line_count}" = "12" ]
  first_line=$(printf '%s\n' "${output}" | head -n 1)
  [ "${first_line}" = "9" ]
}

# ---------- ランダム入力（クラッシュ検知の簡易ファジング）----------

@test "random byte input does not crash with valid integer options" {
  # 少量のランダム入力を流し、想定入力以外でも非ゼロ終了しないことを確認する。
  # /dev/urandom を直接パイプで細切れに読むと、GitHub Actions の macOS ランナーで
  # 読み出しが極端に遅くなり無限にハングする既知の問題があるため、300 バイトを 1 回で読む。
  # 配布イメージ（BusyBox）にも無い openssl には頼らず、入力が空でないことも確かめる。
  # macOS の base64 は改行を入れないため、fold で行に分ける。
  input="${BATS_TEST_TMPDIR}/input"
  for _ in 1 2 3 4 5; do
    head -c 300 /dev/urandom | base64 | LC_ALL=C tr -dc 'A-Za-z0-9' | fold -w 40 >"${input}"
    [ -s "${input}" ]
    run bash -c "'${TT}' -t1 -b1 -l1 -r1 <'${input}'"
    [ "${status}" -eq 0 ]
  done
}

@test "random valid integer combinations do not crash" {
  for _ in 1 2 3 4 5 6 7 8; do
    t=$((RANDOM % 5))
    b=$((RANDOM % 5))
    l=$((RANDOM % 5))
    r=$((RANDOM % 5))
    run bash -c "printf '%s\n' {1..30} | '${TT}' -t${t} -b${b} -l${l} -r${r}"
    [ "${status}" -eq 0 ]
  done
}
