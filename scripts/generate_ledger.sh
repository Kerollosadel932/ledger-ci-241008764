#!/usr/bin/env bash

MAINTAINER_ID="241008764"
HIGH_VALUE_LIMIT=700
CARD_NUMBER=4111-2222-3333-4444
INPUT_DIR="${1:-batches}"

if [[ ! -d "$INPUT_DIR" ]]; then
    echo "Error: Directory not found: $INPUT_DIR" >&2
    exit 1
fi

shopt -s nullglob
csv_files=("$INPUT_DIR"/*.csv)

if [[ ${#csv_files[@]} -eq 0 ]]; then
    echo "Error: No CSV files found in $INPUT_DIR" >&2
    exit 1
fi

total_transactions=0
approved_volume=0
issues=0
high_value=0

declare -A category_transactions
declare -A category_approved
declare -A category_issues

for file in "${csv_files[@]}"; do
    while IFS=, read -r tx_id category status amount; do
        [[ -z "$tx_id" ]] && continue

        if [[ ! ${category_transactions[$category]+exists} ]]; then
            category_transactions["$category"]=0
            category_approved["$category"]=0
            category_issues["$category"]=0
        fi

        ((total_transactions += 1))

        if [[ "$status" == "APPROVED" ]]; then
            ((approved_volume += amount))
            ((category_approved["$category"] += amount))
        else
            ((issues += 1))
            ((category_issues["$category"] += 1))
        fi

        if (( amount > HIGH_VALUE_LIMIT )); then
            ((high_value += 1))
        fi

        ((category_transactions["$category"] += 1))
    done < "$file"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $MAINTAINER_ID"
echo "-Total Transactions: $total_transactions"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $issues"
echo "-High-Value Transactions (>$HIGH_VALUE_LIMIT): $high_value"

echo
echo "## Breakdown by Category"

mapfile -t sorted_categories < <(printf '%s\n' "${!category_transactions[@]}" | sort)

for category in "${sorted_categories[@]}"; do
    if (( category_issues["$category"] > 0 )); then
        label="REVIEW"
    else
        label="CLEAR"
    fi

    echo "-$category: ${category_transactions[$category]} transactions (\$${category_approved[$category]} approved, ${category_issues[$category]} issues) [$label]"
done
