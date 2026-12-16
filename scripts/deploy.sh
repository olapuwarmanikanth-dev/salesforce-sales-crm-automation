#!/usr/bin/env bash
# Deploys the project to an org you have already authorised with `sf org login web --alias <alias>`.
# Usage: scripts/deploy.sh <org-alias> [--with-sample-data]
# Nothing here stores credentials; the enrichment API key is entered in Setup afterwards (see docs/setup.md).
set -euo pipefail

ORG="${1:?usage: scripts/deploy.sh <org-alias> [--with-sample-data]}"
SAMPLE="${2:-}"

echo "1/5 Org settings and sharing model"
sf project deploy start --target-org "$ORG" --source-dir config/org-settings --source-dir config/sharing --wait 20

echo "2/5 Application metadata, Apex and flows (runs the project's local Apex tests)"
sf project deploy start --target-org "$ORG" --source-dir force-app --test-level RunLocalTests --wait 40

echo "3/5 Integration metadata (named credential, external credential, principal access)"
sf project deploy start --target-org "$ORG" --source-dir config/integration --wait 20

echo "4/5 Reports and dashboard"
sf project deploy start --target-org "$ORG" --source-dir analytics --wait 20

echo "5/5 Permission sets for the running user"
sf org assign permset --target-org "$ORG" --name CRM_Admin --name Company_Enrichment_Access

if [[ "$SAMPLE" == "--with-sample-data" ]]; then
  echo "Loading fictional sample data"
  sf apex run --target-org "$ORG" --file scripts/apex/sample-data.apex
fi

echo "Done. Schedule the KPI batch with scripts/apex/schedule-kpi.apex if you want nightly KPIs."
