#!/usr/bin/env bash
failures=0
check_structure() {
  echo "Phase 1: Checking folder structure"
  if [[ ! -d "batches" ]]; then
    echo "[FAIL] batches folder not found"
    failures=$((failures + 1))
  else
    echo "[PASS] batches folder found"
  fi
  if [[ ! -d "scripts" ]]; then
    echo "[FAIL] scripts folder not found"
    failures=$((failures + 1))
  else
    echo "[PASS] scripts folder found"
  fi
  if [[ ! -d "tests/sample_batches" ]]; then
    echo "[FAIL] tests/sample_batches folder not found"
    failures=$((failures + 1))
  else
    echo "[PASS] tests/sample_batches folder found"
  fi
  if [[ ! -f "tests/expected_output.txt" ]]; then
    echo "[FAIL] tests/expected_output.txt not found"
    failures=$((failures + 1))
  else
    echo "[PASS] tests/expected_output.txt found"
  fi
}
check_scripts() {
  echo "Phase 2: Checking scripts"
  local script
  local first_line
  for script in scripts/*.sh; do
    first_line=$(head -n 1 "$script")
    if [[ "$first_line" != "#!/usr/bin/env bash" && "$first_line" != "#!/bin/bash" ]]; then
      echo "[FAIL] $script has wrong first line"
      failures=$((failures + 1))
    fi
    if [[ ! -x "$script" ]]; then
      echo "[FAIL] $script is not executable"
      failures=$((failures + 1))
    fi
    if ! bash -n "$script"; then
      echo "[FAIL] $script has syntax errors"
      failures=$((failures + 1))
    fi
  done
}
check_secrets() {
  echo "Phase 3: Scanning for secrets"
  if grep -rnE --exclude="check_ledger.sh" "CARD_NUMBER=|CVV=|SECRET_KEY=" batches/ scripts/; then
    echo "[FAIL] secret found in files"
    failures=$((failures + 1))
  else
    echo "[PASS] no secrets found"
  fi
}
check_batches() {
  echo "Phase 4: Checking csv files"
  local file
  local tx_id category status amount extra
  for file in batches/*.csv; do
    if [[ ! -s "$file" ]]; then
      echo "[FAIL] $file is empty"
      failures=$((failures + 1))
    fi
    while IFS=, read -r tx_id category status amount extra; do
      if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
        echo "[FAIL] $file has wrong number of columns: $tx_id,$category,$status,$amount,$extra"
        failures=$((failures + 1))
      fi
      if ! [[ "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
        echo "[FAIL] $file has invalid status: $status"
        failures=$((failures + 1))
      fi
      if ! [[ "$amount" =~ ^[0-9]+$ ]]; then
        echo "[FAIL] $file has invalid amount: $amount"
        failures=$((failures + 1))
      fi
    done < "$file"
  done
}
check_functional_test() {
  echo "Phase 5: Running functional test"
  if ! diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
    echo "[FAIL] output does not match expected_output.txt"
    failures=$((failures + 1))
  else
    echo "[PASS] output matches expected_output.txt"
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
