#!/usr/bin/env bash
# Runs all local Apex tests with code coverage. Usage: scripts/apex/run-tests.sh <org-alias>
set -euo pipefail
sf apex run test --target-org "${1:?org alias}" --test-level RunLocalTests --code-coverage --result-format human --wait 30
