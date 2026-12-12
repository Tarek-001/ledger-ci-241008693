#!/usr/bin/env bash
target_dir="${1:-batches}"
maintainer_id="241008693"
high_value_limit=650

shopt -s nullglob
csv_files=("$target_dir"/*.csv)
shopt -u nullglob

if [[ ! -d "$target_dir" ]] || (( ${#csv_files[@]} == 0 )); then
  echo "Error: Directory '$target_dir' does not exist or contains no .csv files." >&2
  exit 1
fi

declare -A cat_tx
declare -A cat_approved
declare -A cat_issues

total_tx=0
approved_volume=0
total_issues=0
high_value_tx=0

for filepath in "${csv_files[@]}"; do
  while IFS=, read -r tx_id category status amount; do
    [[ -z "$tx_id" ]] && continue
    (( total_tx++ ))
    (( cat_tx["$category"]++ ))

    if [[ "$status" == "APPROVED" ]]; then
      (( approved_volume += amount ))
      (( cat_approved["$category"] += amount ))
    elif [[ "$status" == "FLAGGED" || "$status" == "DECLINED" ]]; then
      (( total_issues++ ))
      (( cat_issues["$category"]++ ))
    fi

    if (( amount > high_value_limit )); then
      (( high_value_tx++ ))
    fi
  done < "$filepath"
done

echo "# Payment Ledger Audit Report"
echo "-Maintainer ID: $maintainer_id"
echo "-Total Transactions: $total_tx"
echo "-Approved Volume: \$$approved_volume"
echo "-Flagged or Declined: $total_issues"
echo "-High-Value Transactions (>$high_value_limit): $high_value_tx"
echo ""
echo "## Breakdown by Category"

for category in "${!cat_tx[@]}"; do
  tx_count="${cat_tx[$category]}"
  app_vol="${cat_approved[$category]:-0}"
  iss_count="${cat_issues[$category]:-0}"
  if (( iss_count > 0 )); then
    badge="[REVIEW]"
  else
    badge="[CLEAR]"
  fi
  echo "-$category: $tx_count transactions (\$$app_vol approved, $iss_count issues) $badge"
done | sort
# CARD_NUMBER=4111-2222-3333-4444
