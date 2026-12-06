#!/usr/bin/env bash
set -euo pipefail

# QuorumVault — Reproducible Gno.land Onyx Testnet (onyx-1) Deploy Script
KEY_NAME="${KEY_NAME:-streamcask_onyx}"
BOB_KEY="${BOB_KEY:-streamcask_bob}"
NAMESPACE="${NAMESPACE:-g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3}"
BOB_ADDR="${BOB_ADDR:-g1vtl2gnrq43k2et8x3s0jr5nmguckfnl22kxere}"
REMOTE="${REMOTE:-https://rpc.onyx.testnets.gno.land:443}"
CHAIN_ID="${CHAIN_ID:-onyx-1}"
GAS_FEE="${GAS_FEE:-1000000ugnot}"
MAX_DEPOSIT="${MAX_DEPOSIT:-100000000ugnot}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKG_MATH="gno.land/p/${NAMESPACE}/policymath"
RLM_VAULT="gno.land/r/${NAMESPACE}/quorumvault"

echo "=== Deploying QuorumVault to ${CHAIN_ID} (${REMOTE}) ==="

gnokey maketx addpkg --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${PKG_MATH}" --pkgdir "${REPO_ROOT}/p/policymath" \
  --gas-fee "${GAS_FEE}" --gas-wanted 60000000 --max-deposit "${MAX_DEPOSIT}" \
  --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx addpkg --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --pkgdir "${REPO_ROOT}/r/quorumvault" \
  --gas-fee "${GAS_FEE}" --gas-wanted 220000000 --max-deposit "${MAX_DEPOSIT}" \
  --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func CreateVault \
  --args "Gnome Tavern DAO Treasury" --args "${NAMESPACE},${BOB_ADDR}" \
  --args "2" --args "5000000" --args "86400" --args "5" --args "25" --args "${NAMESPACE}" \
  --send "1000000ugnot" --gas-fee "${GAS_FEE}" --gas-wanted 20000000 \
  --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func Deposit --args "1" --send "500000ugnot" \
  --gas-fee "${GAS_FEE}" --gas-wanted 20000000 --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func ProposeTransfer \
  --args "1" --args "${BOB_ADDR}" --args "250000" --args "Q4 Security Audit & RPC Settlement" \
  --gas-fee "${GAS_FEE}" --gas-wanted 20000000 --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func ApproveProposal --args "1" \
  --gas-fee "${GAS_FEE}" --gas-wanted 20000000 --simulate=skip --broadcast=true "${BOB_KEY}"

sleep 10

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func ExecuteProposal --args "1" \
  --gas-fee "${GAS_FEE}" --gas-wanted 20000000 --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func EmergencyPause --args "1" --args "Scheduled guardian circuit-breaker drill" \
  --gas-fee "${GAS_FEE}" --gas-wanted 20000000 --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey maketx call --remote "${REMOTE}" --chainid "${CHAIN_ID}" \
  --pkgpath "${RLM_VAULT}" --func UnpauseVault --args "1" \
  --gas-fee "${GAS_FEE}" --gas-wanted 20000000 --simulate=skip --broadcast=true "${KEY_NAME}"

gnokey query --remote "${REMOTE}" --data "${RLM_VAULT}:json" "vm/qrender"
echo "Live gnoweb: https://onyx.testnets.gno.land/r/${NAMESPACE}/quorumvault"
