#!/usr/bin/env bash
#
# scripts_sh/deploy-factory.sh <rpc url> [<rpc url>...] [-- <extra ignition args>]
# FORK_URLS="<rpc url>,<rpc url>" scripts_sh/deploy-factory.sh

set -uo pipefail

cd "$(dirname "$0")/.."
source scripts_sh/lib.sh

deploy_one() {
  local url=$1 id=$2 args=() deployment="chain-$2" i
  for ((i = 0; i < ${#EXTRA_ARGS[@]}; i++)); do
    if [ "${EXTRA_ARGS[i]}" = "--deployment-id" ]; then
      deployment="${EXTRA_ARGS[i + 1]}-$id"
      args+=(--deployment-id "$deployment")
      i=$((i + 1))
    else
      args+=("${EXTRA_ARGS[i]}")
    fi
  done

  local status factory
  
  FORK_URL=$url npx hardhat ignition deploy ignition/modules/KiteFactory.ts \
    --parameters ignition/parameters/KiteFactory.json \
    --network mainnet ${args[@]+"${args[@]}"} >&2
  status=$?

  factory=$(json_field "ignition/deployments/$deployment/deployed_addresses.json" "KiteFactoryModule#KiteFactoryProxy")
  echo "$factory"
  [ "$status" -eq 0 ] && return 0
  [ -n "$factory" ] && return 2
  return 1
}

parse_args "$@" || exit 1
deploy_all
