#!/usr/bin/env bash

failures=0

check_structure() {
    echo "Phase 1: Checking project structure..."

    local required_paths=(
        "batches"
        "scripts"
        "tests"
        "tests/sample_batches"
        "tests/expected_output.txt"
    )

    for path in "${required_paths[@]}"; do
        if [[ -e "$path" ]]; then
            echo "PASS: $path exists"
        else
            echo "FAIL: $path is missing"
            ((failures += 1))
        fi
    done
}

check_syntax() {
    echo "Phase 2: Checking shell scripts..."

    for script in scripts/generate_ledger.sh scripts/check_ledger.sh; do
        if [[ -f "$script" ]] && [[ "$(head -n 1 "$script")" == "#!/usr/bin/env bash" ]] && [[ -x "$script" ]] && bash -n "$script"; then
            echo "PASS: $script"
        else
            echo "FAIL: $script"
            ((failures += 1))
        fi
    done
}

check_secrets() {
    echo "Phase 3: Scanning for secrets..."

    if grep -rnE --exclude="check_ledger.sh" 'CARD_NUMBER=|CVV=|SECRET_KEY=' batches scripts; then
        echo "FAIL: Potential secrets found"
        ((failures += 1))
    else
        echo "PASS: No secrets found"
    fi
}

check_csv_data() {
    echo "Phase 4: Validating CSV files..."

    local csv_files=(batches/*.csv tests/sample_batches/*.csv)

    if [[ ! -e "${csv_files[0]}" ]]; then
        echo "FAIL: No CSV files found"
        ((failures += 1))
        return
    fi

    for file in "${csv_files[@]}"; do
        local line_number=0

        while IFS= read -r line || [[ -n "$line" ]]; do
            ((line_number += 1))

            IFS=, read -r tx_id category status amount extra <<< "$line"

            if [[ -z "$tx_id" || -z "$category" || -n "$extra" ]]; then
                echo "FAIL: Invalid columns in $file at line $line_number"
                ((failures += 1))
                continue
            fi

            if [[ ! "$status" =~ ^(APPROVED|DECLINED|FLAGGED)$ ]]; then
                echo "FAIL: Invalid status in $file at line $line_number"
                ((failures += 1))
            fi

            if [[ ! "$amount" =~ ^[0-9]+$ ]]; then
                echo "FAIL: Invalid amount in $file at line $line_number"
                ((failures += 1))
            fi
        done < "$file"
    done
}

check_functional_test() {
    echo "Phase 5: Running functional test..."

    if diff -u <(./scripts/generate_ledger.sh tests/sample_batches) tests/expected_output.txt; then
        echo "PASS: Generated report matches expected output"
    else
        echo "FAIL: Generated report does not match expected output"
        ((failures += 1))
    fi
}

check_structure
check_syntax
check_secrets
check_csv_data
check_functional_test

echo

if (( failures == 0 )); then
    echo "RESULT: ALL CHECKS PASSED!"
    exit 0
else
    echo "RESULT: $failures CHECK(S) FAILED!" >&2
    exit 1
fi
