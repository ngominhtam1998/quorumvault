# QuorumVault — DoraHacks Gnome Tavern Hackathon Submission Pack

> **Hackathon:** Gnome Tavern Hackathon | Gno.land (`https://dorahacks.io/hackathon/gnome-tavern/detail`)  
> **Rule Compliance:** Project name **`QuorumVault`** (no `"Gno"` prefix), 100% original MIT open-source codebase, composable pure Gno library (`p/policymath`) + hardened stateful realm (`r/quorumvault`), zero npm dependencies, `$0.00` external API billing.

---

## Copy-Paste DoraHacks BUIDL Fields

### Project Name
`QuorumVault`

### Tagline / One-Liner (<= 120 chars)
`Deterministic M-of-N multi-sig treasury with value-scaled timelocks, rolling epoch caps & guardian circuit breaker.`

### Links
- **GitHub Repository (MIT):** `https://github.com/ngominhtam1998/quorumvault`
- **Live Interactive Web Console (GitHub Pages):** `https://ngominhtam1998.github.io/quorumvault/`
- **Onyx-1 Pure Package (`p/policymath`):** `https://onyx.testnets.gno.land/p/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/policymath`
- **Onyx-1 Stateful Realm (`r/quorumvault`):** `https://onyx.testnets.gno.land/r/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/quorumvault`
- **Cover Banner (`1200×675`):** `media/cover_1200x675.png`
- **Demo Video (`1080p 30fps`, Gate-3 Verified):** `media/quorumvault_demo_1080p.mp4` _(YouTube link populated upon serialized publish)_

### Project Description (Copy-Paste Ready)
**QuorumVault** is a deterministic, defense-in-depth **M-of-N multi-signature treasury protocol** built from scratch for **Gno.land (`onyx-1`)**. It solves four critical treasury failure modes faced by post-mainnet DAOs, validator sets, and grant committees: flat timelock friction, epoch-boundary double-drain attacks, timelock pre-aging via approval revocation, and guardian key-loss bricking.

#### Key Innovations & Architecture (Gno v1.8 / `gno = "0.9"`)
1. **Composable Pure Policy Library (`gno.land/p/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/policymath`)**
   - **Canonical Signer Validator (`ParseAndCanonicalizeSigners`, `ValidatePolicy`):** Lexicographically sorts up to 32 Bech32 signers; rejects duplicates, empty/invalid addresses, bad thresholds, negative caps, and invalid delay bands.
   - **Value-Scaled Timelock Calculator (`RequiredDelaySec`):** Scales execution delay smoothly and monotonically from `minDelaySec` (routine operational payouts) to `maxDelaySec` (large treasury transfers) using exact zero-dependency **128-bit unsigned `MulDivFloor`/`MulDivCeil`** verified up to `math.MaxInt64`.
   - **Weighted Two-Bucket Rolling Epoch Spending Cap (`CheckAndConsumeEpochCap`):** Uses O(1) storage (`WindowStart`, `CurrentSpent`, `PrevSpent`) with conservative ceiling carry-over `ceil(PrevSpent * (epochDuration - elapsed) / epochDuration)` — mathematically closing the classic 200% midnight-boundary double-drain exploit without unbounded per-tx arrays.
2. **Hardened Stateful Treasury Realm (`gno.land/r/g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3/quorumvault`)**
   - **Gno v1.8 Security Invariants:** Anti-phishing `cur.Previous().Address()` auth (never `OriginCaller`), direct EOA `cur.Previous().IsUserCall()` + single-denom `ugnot` deposit guards, explicit `realmBalance >= totalVaultFunds` solvency invariant, and Checks-Effects-Interactions before every `banker.SendCoins` settlement.
   - **Full 9-Function Treasury Lifecycle:** `CreateVault` (with optional initial `ugnot` deposit), `Deposit`, `ProposeTransfer`, `ApproveProposal`, `RevokeApproval` (resets `EarliestExecUnix` if approvals drop below quorum), `ExecuteProposal`, `CancelProposal`, `EmergencyPause`, and `UnpauseVault` (guardian fast-path OR M-of-N signer quorum override so a lost guardian key can never permanently lock funds).
   - **O(log n) AVL Storage, JSON RPC API & Native `gnoweb` UI:** `GetStatsJSON()`, `ListVaultsJSON()`, `GetVaultJSON()`, `ListProposalsJSON()`, `GetProposalJSON()`, and `Render(path)` routes (`""`, `vault/<id>`, `proposal/<id>`, `json`) with clickable `txlink` actions.
3. **46/46 Passing Local Gno VM Tests (`0` Failures)**
   - `22` unit & property tests in `p/policymath` + `24` lifecycle & security attack tests in `r/quorumvault` (`gno test -v ./p/policymath ./r/quorumvault`).
4. **Zero-Dependency Interactive Web Console (`https://ngominhtam1998.github.io/quorumvault/`)**
   - Connects directly to live `https://rpc.onyx.testnets.gno.land:443` (`/status` + `abci_query` `vm/qrender`), displays live vault queues & interactive M-of-N signer approval matrices, demonstrates the Guardian Circuit Breaker & quorum override, embeds a **bit-exact BigInt Value-Scaled Timelock & Rolling Epoch-Cap Stress Simulator** (including a 1-click Boundary Double-Drain Attack preset), and generates copy-ready `gnokey maketx call` / Adena Wallet transactions.

### Turnkey Onyx-1 On-Chain Verification Script
Run `.\scripts\deploy_onyx.ps1` (or `./scripts/deploy_onyx.sh`) to deploy `p/policymath` + `r/quorumvault` and broadcast all 6 lifecycle TXs (`CreateVault`, `Deposit`, `ProposeTransfer`, `ApproveProposal` from co-signer `streamcask_bob`, `ExecuteProposal` after value-scaled timelock, `EmergencyPause` + `UnpauseVault`), outputting structured JSON receipts (`scripts/onyx_receipts.json`).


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
