# QuorumVault

> **Deterministic M-of-N Multi-Sig Treasury, Value-Scaled Timelock Queue, Weighted Two-Bucket Rolling Epoch Spending Caps & Overridable Guardian Circuit Breaker on Gno.land (`onyx-1`).**

![QuorumVault Cover](media/cover_1200x675.png)

[![License: MIT](https://img.shields.io/badge/License-MIT-38bdf8.svg)](LICENSE)
[![Gno VM Tests](https://img.shields.io/badge/Gno%20VM%20Tests-46%2F46%20PASS-22c55e.svg)](#verification--test-suite)
[![Live Web Console](https://img.shields.io/badge/Live%20Console-GitHub%20Pages-6366f1.svg)](https://ngominhtam1998.github.io/quorumvault/)

---

## Live Links & On-Chain Paths (`onyx-1`)

| Resource | Link / Path |
|---|---|
| **Live Interactive Web Console (GitHub Pages)** | https://ngominhtam1998.github.io/quorumvault/ |
| **Pure Policy Math Package (`gno.land/p/...`)** | `gno.land/p/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/policymath` |
| **Stateful Treasury Realm (`gno.land/r/...`)** | `gno.land/r/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/quorumvault` |
| **gnoweb Realm View** | https://onyx.testnets.gno.land/r/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/quorumvault |
| **gnoweb Pure Package** | https://onyx.testnets.gno.land/p/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/policymath |
| **Demo Video (1080p 30fps)** | [`media/quorumvault_demo_1080p.mp4`](media/quorumvault_demo_1080p.mp4) |

---

## Why QuorumVault?

Post-mainnet DAOs, validator collectives, and grant committees on Gno.land face four chronic treasury vulnerabilities when relying on flat multi-signatures or fixed-window spending limits:

1. **Flat Timelock Dilemma:** A `0s` timelock allows instant total drainage if threshold keys are phished, while a uniform 48-hour timelock paralyzes small routine operational expenses.
2. **Epoch-Boundary Double-Drain Attack:** Naive fixed-bucket daily limits reset sharply at midnight (`00:00:00`), letting a compromised signer subset drain **100% at `23:59:59`** and another **100% at `00:00:01`** — extracting **200% of cap in 2 seconds**.
3. **Timelock Pre-Aging:** Revoking and re-approving a queued proposal without resetting `EarliestExecUnix` allows attackers to bypass review periods.
4. **Guardian Key-Loss Bricking:** Emergency pause roles without a signer-quorum recovery override can permanently freeze treasury funds if the guardian key is lost or turns adversarial.

**QuorumVault** solves all four cleanly in pure, zero-dependency Gno (`gno = "0.9"`):

- **Value-Scaled Timelock (`policymath.RequiredDelaySec`):** Routine payouts execute near `minDelaySec`, while large transfers monotonically scale up to `maxDelaySec` using exact 128-bit overflow-safe arithmetic (`minDelay + floor((maxDelay - minDelay) * amount / epochCap)`).
- **Weighted Two-Bucket Rolling Epoch Cap (`policymath.CheckAndConsumeEpochCap`):** Stores only 3 `int64` fields (`WindowStart`, `CurrentSpent`, `PrevSpent`) in O(1) storage and carries prior epoch spend forward via conservative ceiling rounding (`ceil(PrevSpent * (dur - elapsed) / dur)`), provably closing the 200% boundary burst exploit.
- **Revoke-Safe Execution Queue (`r/quorumvault`):** Dropping approvals below threshold immediately reverts `Queued -> Pending` and clears `EarliestExecUnix`, forcing a fresh full review window upon re-quorum.
- **Overridable Guardian Circuit Breaker (`EmergencyPause` / `UnpauseVault`):** Guardian freezes all new proposals and queued executions in 1 TX, while either the guardian OR an M-of-N signer quorum can safely unpause.

---

## Architecture

```text
quorumvault/
├── gnowork.toml
├── p/policymath/                  # Pure composable treasury policy engine (zero state, zero external deps)
│   ├── gnomod.toml                # module = "gno.land/p/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/policymath"
│   ├── policymath.gno             # Canonicalizer, ValidatePolicy, RequiredDelaySec, 2-bucket EpochCap, 128-bit MulDiv
│   └── policymath_test.gno        # 22 unit & property tests (overflow at MaxInt64, monotonicity, boundary bursts)
├── r/quorumvault/                 # Hardened stateful ugnot multi-sig treasury realm (Gno v1.8 / Onyx-1)
│   ├── gnomod.toml                # module = "gno.land/r/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/quorumvault"
│   ├── types.gno                  # Vault, Proposal, EffectiveStatus, deterministic JSON serializers
│   ├── quorumvault.gno            # 9 lifecycle entrypoints + JSON RPC getters + strict solvency & auth guards
│   ├── render.gno                 # Native gnoweb Markdown UI ("", "vault/<id>", "proposal/<id>", "json")
│   └── quorumvault_test.gno       # 24 full lifecycle & adversarial attack tests
├── docs/
│   └── index.html                 # Zero-dependency live Onyx-1 RPC console + bit-exact BigInt simulator + CLI builder
├── scripts/
│   ├── deploy_onyx.ps1            # Turnkey Onyx-1 addpkg + 6-TX lifecycle script (Windows PowerShell)
│   └── deploy_onyx.sh             # Turnkey Onyx-1 addpkg + 6-TX lifecycle script (Linux/macOS Bash)
└── media/                         # Cover art, 4 QA-verified dashboard screenshots & 1080p demo video
```

### Security Invariants (`r/quorumvault`)
- **Anti-Phishing Caller Authentication:** Strictly uses `cur.Previous().Address()` (never `OriginCaller`).
- **Anti-Phantom-Send Deposit Guard:** `CreateVault` (with coins) and `Deposit` strictly enforce `cur.Previous().IsUserCall()`, single-denom `ugnot`, and live on-chain solvency `realmBalance >= totalVaultFunds + amount`.
- **Checks-Effects-Interactions (CEI):** All vault balance, rolling epoch spend, proposal status, and global TVL updates commit before `banker.SendCoins`.
- **Multi-Vault Isolation:** Pausing or draining Vault #1 never impacts Vault #2's balance, epoch window, or solvency.

---

## Verification & Test Suite

Run the full local Gno VM test suite (`46/46 PASS`, `0` failures):

```bash
gno test -v ./p/policymath ./r/quorumvault
```

- **`p/policymath` (`22/22 PASS`):** Canonical Bech32 sorting & deduplication, threshold/cap/delay validation, `RequiredDelaySec` 120-step monotonicity, `math.MaxInt64` 128-bit overflow safety, boundary double-drain defense (`277 ugnot` exact carry-over remainder at `t = epoch + 1s`), linear midpoint decay, multi-epoch alignment, uncapped mode, and non-monotonic clock guards.
- **`r/quorumvault` (`24/24 PASS`):** Optional & top-up deposits, code-realm anti-phishing & phantom send rejection, full 2-of-3 lifecycle with value-scaled timelock, 1-of-N immediate queuing, small vs large payout timelock divergence, premature execution rejection, non-signer & double-approve rejection, revoke-below-quorum timelock reset, multi-proposal rolling epoch cap & rollover, emergency pause blocking new proposals & ready executions, guardian unpause & M-of-N signer quorum override, proposer/guardian cancellation, multi-vault isolation, JSON pagination, and all `gnoweb` `Render()` routes.

---

## One-Command Onyx-1 Deployment & 6-TX Verification

```powershell
# PowerShell (Windows)
.\scripts\deploy_onyx.ps1

# Bash (Linux / macOS)
./scripts/deploy_onyx.sh
```

Executes `addpkg` for `p/policymath` and `r/quorumvault`, then broadcasts 6 live lifecycle transactions:
1. `CreateVault` (2-of-2 canonical signers, `5 GNOT / 24h` rolling cap, `5s–25s` scaled timelock, `1 GNOT` initial deposit)
2. `Deposit` (`+0.5 GNOT` treasury top-up -> `1.5 GNOT` balance)
3. `ProposeTransfer` (`0.25 GNOT` settlement -> deterministic `6s` value-scaled timelock)
4. `ApproveProposal` (from co-signer `streamcask_bob` -> hits `2/2` quorum & starts timelock)
5. `ExecuteProposal` (after timelock maturation -> settles `0.25 GNOT`, updates rolling cap)
6. `EmergencyPause` + `UnpauseVault` (live guardian circuit-breaker drill, leaving Vault #1 active)

---

## Screenshots

| Treasury Control Plane & M-of-N Signer Matrix | Guardian Emergency Circuit Breaker & Quorum Override |
|---|---|
| ![Dashboard Overview](media/01_dashboard_overview.png) | ![Circuit Breaker Paused](media/02_circuit_breaker_paused.png) |

| Value-Scaled Timelock & Rolling Cap Attack Simulator | Copy-Ready `gnokey` & Adena Transaction Builder |
|---|---|
| ![Timelock & Epoch Simulator](media/03_timelock_epoch_simulator.png) | ![CLI & Adena Builder](media/04_cli_adena_builder.png) |

---

## License

Released under the [MIT License](LICENSE). Built for the **Gnome Tavern Hackathon | Gno.land**.


## Verified Live `onyx-1` Deployment & 9 Signed Transactions (`2026-12-06`)

- **Live Pure Package (`gnoweb`):** `https://onyx.testnets.gno.land/p/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/policymath`
- **Live Stateful Realm (`gnoweb`):** `https://onyx.testnets.gno.land/r/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/quorumvault`
- **Live Public YouTube Demo (`2:21`, 1080p, -14.0 LUFS):** `https://youtu.be/3PimCythBCk`
- **Live `vm/qrender` Solvency Proof:** `totalVaults=1`, `totalProposals=1`, `totalExecutedProposals=1`, `totalDepositedUgnot=1500000`, `totalExecutedUgnot=250000`, `totalVaultFundsUgnot=1250000`, `realmBalanceUgnot=1250000`, `solvent=true`.

| Step | Height | Gas Used | TX Hash |
|---|---:|---:|---|
| 1/9 addpkg policymath | `#1659072` | `33830900` | `i0u7lE4qS0roIyTysb1niOtZSyc/J7PGUtMwaZiE5RA=` |
| 2/9 addpkg quorumvault | `#1659074` | `94349409` | `nJYgmtBZgvD09Ij/C5lkzqajP3kWI+J/3RmWB5SZcYw=` |
| 3/9 CreateVault (2-of-2, 1 GNOT) | `#1659158` | `8586859` | `(confirmed height 1659158)` |
| 4/9 Deposit (+0.5 GNOT) | `#1659168` | `7095395` | `YwSb3OBXMmTW1XCqf89qPjJUdZvWHV9LHiFez7tTqU4=` |
| 5/9 ProposeTransfer (0.25 GNOT, 6s delay) | `#1659170` | `8449958` | `XySm3d3b4EjAODJ71AQKlLZP8Mw/Ej1ooOuW5n2OXdk=` |
| 6/9 ApproveProposal #1 (streamcask_bob) | `#1659172` | `7956683` | `m1E6PWCYv3F7oZOfuvT+oRQAl8e2D0H13Hm1D23go+U=` |
| 7/9 ExecuteProposal #1 (0.25 GNOT settled) | `#1659176` | `8992163` | `nyj5+GTj+x9AuqZOZhHl6ggu0l5nqVFnBQBLIsjGrrU=` |
| 8/9 EmergencyPause (guardian drill) | `#1659178` | `6819285` | `Mi+fQZdFHaC2oGDzJShFFxRWxVniTKlGD5XzW6QRsXw=` |
| 9/9 UnpauseVault (guardian resume) | `#1659180` | `6795275` | `xNVSSk7iRb8P9Rl9Hn7IQjYix/b6rCe+wm/GGTfN/B0=` |
