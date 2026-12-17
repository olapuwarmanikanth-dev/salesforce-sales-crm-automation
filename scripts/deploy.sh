#!/usr/bin/env bash
# Deploys the project to an org you have already authorised with `sf org login web --alias <alias>`.
# Usage: scripts/deploy.sh <org-alias> [--with-sample-data]
# Nothing here stores credentials; the enrichment API key is entered in Setup afterwards (see docs/setup.md).
#
# Order matters: on current API versions Apex runs database operations in user mode, so the tests can
# only see the project's custom fields once the CRM_Admin permission set is assigned. Metadata is
# deployed first, the permission sets are assigned, and then every local Apex test is run.
# (A production org requires tests during the deploy itself; see docs/setup.md.)
set -euo pipefail

ORG="${1:?usage: scripts/deploy.sh <org-alias> [--with-sample-data]}"
SAMPLE="${2:-}"

echo "1/6 Org settings and sharing model"
sf project deploy start --target-org "$ORG" --source-dir config/org-settings --source-dir config/sharing --wait 20

echo "2/6 Application metadata, Apex and flows"
sf project deploy start --target-org "$ORG" --source-dir force-app --test-level NoTestRun --wait 40

echo "3/6 Integration metadata (named credential, external credential, principal access)"
sf project deploy start --target-org "$ORG" --source-dir config/integration --wait 20

echo "4/6 Reports and dashboard"
sf project deploy start --target-org "$ORG" --source-dir analytics --wait 20

echo "5/6 Permission sets for the running user"
sf org assign permset --target-org "$ORG" --name CRM_Admin --name Company_Enrichment_Access

echo "6/6 All local Apex tests, with coverage"
sf apex run test --target-org "$ORG" --test-level RunLocalTests --code-coverage --result-format human --wait 30

if [[ "$SAMPLE" == "--with-sample-data" ]]; then
  echo "Loading fictional sample data"
  sf apex run --target-org "$ORG" --file scripts/apex/sample-data.apex
fi

echo "Done. Schedule the KPI batch with scripts/apex/schedule-kpi.apex if you want nightly KPIs."
