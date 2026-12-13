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
  run bash -c "printf 'abc\nde\n' | '${TT}' -l100"
  [ "${status}" -eq 0 ]
  # 各行が空文字列になり、行数は維持される
  line_count=$(printf '%s' "${output}" | wc -l | tr -d ' ')
  [ "${line_count}" = "1" ] # printf '%s' は末尾改行を付けないため、2 行のうち最後の \n のみカウントされる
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
  # サニタイズが効かないと sed コマンド文字列へ展開され任意コード実行のリスクがある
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
  # 読み出しが極端に遅くなり無限にハングする既知の問題があるため、
  # openssl rand でまとめて生成してから filter する。
  for _ in 1 2 3 4 5; do
    run bash -c "openssl rand -base64 300 | LC_ALL=C tr -dc 'A-Za-z0-9\n' | head -c 200 | '${TT}' -t1 -b1 -l1 -r1"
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
