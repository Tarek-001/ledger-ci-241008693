#!/usr/bin/env bash

failures=0

check_structure() {
  echo "[Phase 1] Checking repository structure..."
  local dirs=("batches" "scripts" "tests/sample_batches")
  for d in "${dirs[@]}"; do
    if [[ ! -d "$d" ]]; then
      echo "  FAIL: Missing directory '$d'" >&2
      (( failures++ ))
    fi
  done

  if [[ ! -f "tests/expected_output.txt" ]]; then
    echo "  FAIL: Missing file 'tests/expected_output.txt'" >&2
    (( failures++ ))
  fi
}

check_scripts() {
  echo "[Phase 2] Checking script hygiene & syntax..."
  local script first_line
  for script in scripts/*.sh; do
    if [[ ! -f "$script" ]]; then
      echo "  FAIL: No .sh scripts found in scripts/" >&2
      (( failures++ ))
      return
    fi

    first_line=$(head -n 1 "$script")
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      echo "  FAIL: '$script' missing valid bash shebang" >&2
      (( failures++ ))
    fi

    if [[ ! -x "$script" ]]; then
      echo "  FAIL: '$script' is not executable (run chmod +x)" >&2
      (( failures++ ))
    fi

    if ! bash -n "$script"; then
      echo "  FAIL: Syntax error in '$script'" >&2
      (( failures++ ))
    fi
  done
}

check_secrets() {
  echo "[Phase 3] Scanning for leaked secrets..."
  if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches/ scripts/; then
    echo "  FAIL: Sensitive secret pattern detected!" >&2
    (( failures++ ))
  fi
}

check_batches() {
  echo "[Phase 4] Validating batch CSV schemas..."
  local csv line_num tx_id category status amount extra
  for csv in batches/*.csv; do
    if [[ ! -s "$csv" ]]; then
      echo "  FAIL: '$csv' is missing or empty" >&2
      (( failures++ ))
      continue
    fi

    line_num=0
    while IFS=, read -r tx_id category status amount extra || [[ -n "$tx_id" ]]; do
      (( line_num++ ))
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        echo "  FAIL: '$csv' line $line_num must have exactly 4 columns" >&2
        (( failures++ ))
      fi
      if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "  FAIL: '$csv' line $line_num has invalid STATUS '$status'" >&2
        (( failures++ ))
      fi
      if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
        echo "  FAIL: '$csv' line $line_num has invalid AMOUNT '$amount'" >&2
        (( failures++ ))
      fi
    done < "$csv"
  done
}

check_functional_test() {
  echo "[Phase 5] Running functional diff test..."
  if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    echo "  FAIL: Functional test output does not match tests/expected_output.txt" >&2
    (( failures++ ))
  fi
}

check_structure
check_scripts
check_secrets
check_batches
check_functional_test

if (( failures == 0 )); then
  echo "RESULT: ALL CHECKS PASSED!"
  exit 0
else
  echo "RESULT: $failures CHECK(S) FAILED!" >&2
  exit 1
fi
