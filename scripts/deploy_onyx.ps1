<#
.SYNOPSIS
  Turnkey deployment & 6-TX on-chain lifecycle verification for QuorumVault
  (p/policymath + r/quorumvault) on Gno.land Onyx Testnet (onyx-1).

.DESCRIPTION
  Deploys gno.land/p/<ns>/policymath and gno.land/r/<ns>/quorumvault, ensures
  the co-signer key (streamcask_bob) has gas, then broadcasts 6 live lifecycle
  transactions (CreateVault, Deposit, ProposeTransfer, ApproveProposal from Bob,
  ExecuteProposal after value-scaled timelock maturation, EmergencyPause + UnpauseVault)
  and prints a machine-readable JSON receipt summary.

.EXAMPLE
  .\scripts\deploy_onyx.ps1
  .\scripts\deploy_onyx.ps1 -UsePasswordStdin -KeyPassword ""
#>
param(
  [string]$KeyName = "streamcask_onyx",
  [string]$BobKeyName = "streamcask_bob",
  [string]$Namespace = "g1hgn99wf05pj3d6yuvmq8cpl30ph78ne8hah8m3",
  [string]$BobAddr = "g1vtl2gnrq43k2et8x3s0jr5nmguckfnl22kxere",
  [string]$Remote = "https://rpc.onyx.testnets.gno.land:443",
  [string]$ChainId = "onyx-1",
  [string]$GnokeyBin = "D:\go\bin\gnokey.exe",
  [string]$GnokeyHome = "D:\go\gnokey_home",
  [string]$GasFee = "1000000ugnot",
  [string]$MaxDeposit = "100000000ugnot",
  [string]$KeyPassword = "",
  [switch]$UsePasswordStdin,
  [switch]$SkipDemoTxs,
  [int]$TimelockSleepSec = 10
)

$ErrorActionPreference = "Stop"
$RepoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
$PkgMathPath = "gno.land/p/$Namespace/policymath"
$RealmPath   = "gno.land/r/$Namespace/quorumvault"

$Receipts = New-Object System.Collections.ArrayList

function Invoke-GnoBroadcast {
  param(
    [string]$Label,
    [string[]]$GnoArgs
  )
  Write-Host "`n[$Label]" -ForegroundColor Yellow
  $finalArgs = @($GnoArgs)
  $prevEap = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  if ($UsePasswordStdin) {
    $finalArgs = @($finalArgs[0..1]) + @("--insecure-password-stdin") + @($finalArgs[2..($finalArgs.Length - 1)])
    $raw = ($KeyPassword | & $GnokeyBin @finalArgs 2>&1 | Out-String)
  } else {
    $raw = (& $GnokeyBin @finalArgs 2>&1 | Out-String)
  }
  $code = $LASTEXITCODE
  $ErrorActionPreference = $prevEap
  Write-Host $raw.Trim()
  if ($code -ne 0) {
    throw "Broadcast failed for '$Label' (exit code $code)."
  }

  $txHash = ""
  $height = ""
  $gasUsed = ""
  if ($raw -match "TX HASH:\s*([^\r\n\s]+)") { $txHash = $Matches[1] }
  if ($raw -match "HEIGHT:\s*([0-9]+)")      { $height = $Matches[1] }
  if ($raw -match "GAS USED:\s*([^\r\n]+)")  { $gasUsed = $Matches[1].Trim() }

  [void]$Receipts.Add([ordered]@{
    step    = $Label
    txHash  = $txHash
    height  = $height
    gasUsed = $gasUsed
  })
}

Write-Host "=== QuorumVault Onyx-1 Deployment ===" -ForegroundColor Cyan
Write-Host "Remote     : $Remote (chainid=$ChainId)"
Write-Host "Primary Key: $KeyName ($Namespace)"
Write-Host "Co-Signer  : $BobKeyName ($BobAddr)"
Write-Host "Math Pkg   : $PkgMathPath"
Write-Host "Realm      : $RealmPath"

# 0. Verify deployer balance before broadcasting
Write-Host "`n[0/9] Checking deployer balance on $ChainId..." -ForegroundColor Yellow
$balOut = & $GnokeyBin query --remote $Remote "bank/balances/$Namespace" 2>&1 | Out-String
Write-Host $balOut.Trim()
if ($balOut -notmatch "ugnot") {
  Write-Host @"
ERROR: Deployer address $Namespace has 0 ugnot on $ChainId.
Fund this address via https://faucet.gno.land (network: onyx-1) and re-run.
"@ -ForegroundColor Red
  exit 1
}

# 1. Deploy pure package p/<ns>/policymath
Invoke-GnoBroadcast -Label "1/9 addpkg policymath" -GnoArgs @(
  "maketx", "addpkg",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $PkgMathPath,
  "--pkgdir", (Join-Path $RepoRoot "p\policymath"),
  "--gas-fee", $GasFee,
  "--gas-wanted", "60000000",
  "--max-deposit", $MaxDeposit,
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

# 2. Deploy stateful realm r/<ns>/quorumvault
Invoke-GnoBroadcast -Label "2/9 addpkg quorumvault" -GnoArgs @(
  "maketx", "addpkg",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--pkgdir", (Join-Path $RepoRoot "r\quorumvault"),
  "--gas-fee", $GasFee,
  "--gas-wanted", "220000000",
  "--max-deposit", $MaxDeposit,
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

if ($SkipDemoTxs) {
  Write-Host "`nDeployment complete (--SkipDemoTxs set)." -ForegroundColor Green
  $summary = [ordered]@{
    chainId   = $ChainId
    policyPkg = $PkgMathPath
    realmPath = $RealmPath
    gnowebUrl = "https://onyx.testnets.gno.land/r/$Namespace/quorumvault"
    receipts  = $Receipts
  }
  Write-Host ($summary | ConvertTo-Json -Depth 5)
  exit 0
}

# Ensure co-signer streamcask_bob has gas to sign ApproveProposal
$bobBalOut = & $GnokeyBin query --remote $Remote "bank/balances/$BobAddr" 2>&1 | Out-String
$bobUgnot = 0L
if ($bobBalOut -match "([0-9]+)ugnot") { $bobUgnot = [int64]$Matches[1] }
if ($bobUgnot -lt 2000000) {
  Invoke-GnoBroadcast -Label "2b/9 fund co-signer gas (streamcask_bob)" -GnoArgs @(
    "maketx", "send",
    "--home", $GnokeyHome,
    "--remote", $Remote,
    "--chainid", $ChainId,
    "--to", $BobAddr,
    "--send", "3000000ugnot",
    "--gas-fee", $GasFee,
    "--gas-wanted", "5000000",
    "--simulate=skip",
    "--broadcast=true",
    $KeyName
  )
}

# 3. Lifecycle TX #1: CreateVault (2-of-2, 5 GNOT / 24h rolling cap, 5s-25s value-scaled timelock, 1 GNOT initial deposit)
Invoke-GnoBroadcast -Label "3/9 CreateVault (2-of-2, 1 GNOT init)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "CreateVault",
  "--args", "Gnome Tavern DAO Treasury",
  "--args", "$Namespace,$BobAddr",
  "--args", "2",
  "--args", "5000000",
  "--args", "86400",
  "--args", "5",
  "--args", "25",
  "--args", $Namespace,
  "--send", "1000000ugnot",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

# 4. Lifecycle TX #2: Deposit (+0.5 GNOT -> 1.5 GNOT treasury balance)
Invoke-GnoBroadcast -Label "4/9 Deposit (+0.5 GNOT to Vault #1)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "Deposit",
  "--args", "1",
  "--send", "500000ugnot",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

# 5. Lifecycle TX #3: ProposeTransfer (0.25 GNOT = 5% of 5 GNOT cap -> delay = 5 + floor(20*0.05) = 6s)
Invoke-GnoBroadcast -Label "5/9 ProposeTransfer (0.25 GNOT, 6s scaled delay)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "ProposeTransfer",
  "--args", "1",
  "--args", $BobAddr,
  "--args", "250000",
  "--args", "Q4 Security Audit & RPC Settlement",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

# 6. Lifecycle TX #4: ApproveProposal from co-signer streamcask_bob (reaches 2/2 quorum, starts 6s timelock)
Invoke-GnoBroadcast -Label "6/9 ApproveProposal #1 (from streamcask_bob)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "ApproveProposal",
  "--args", "1",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $BobKeyName
)

Write-Host "`nWaiting ${TimelockSleepSec}s for value-scaled 6s timelock maturation on $ChainId..." -ForegroundColor Cyan
Start-Sleep -Seconds $TimelockSleepSec

# 7. Lifecycle TX #5: ExecuteProposal #1 (settles 0.25 GNOT to Bob, consumes rolling epoch cap)
Invoke-GnoBroadcast -Label "7/9 ExecuteProposal #1 (0.25 GNOT settled)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "ExecuteProposal",
  "--args", "1",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

# 8. Lifecycle TX #6a & #6b: EmergencyPause + UnpauseVault (guardian circuit breaker drill)
Invoke-GnoBroadcast -Label "8/9 EmergencyPause (guardian drill)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "EmergencyPause",
  "--args", "1",
  "--args", "Scheduled guardian circuit-breaker drill",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

Invoke-GnoBroadcast -Label "9/9 UnpauseVault (guardian resume)" -GnoArgs @(
  "maketx", "call",
  "--home", $GnokeyHome,
  "--remote", $Remote,
  "--chainid", $ChainId,
  "--pkgpath", $RealmPath,
  "--func", "UnpauseVault",
  "--args", "1",
  "--gas-fee", $GasFee,
  "--gas-wanted", "20000000",
  "--simulate=skip",
  "--broadcast=true",
  $KeyName
)

Write-Host "`n=== Live vm/qrender JSON Snapshot ===" -ForegroundColor Green
$qrenderOut = & $GnokeyBin query --remote $Remote --data "${RealmPath}:json" "vm/qrender" 2>&1 | Out-String
Write-Host $qrenderOut.Trim()

$summaryObj = [ordered]@{
  chainId    = $ChainId
  remote     = $Remote
  namespace  = $Namespace
  policyPkg  = $PkgMathPath
  realmPath  = $RealmPath
  gnowebPkg  = "https://onyx.testnets.gno.land/p/$Namespace/policymath"
  gnowebUrl  = "https://onyx.testnets.gno.land/r/$Namespace/quorumvault"
  receipts   = $Receipts
}

$receiptsJson = $summaryObj | ConvertTo-Json -Depth 6
$receiptsPath = Join-Path $PSScriptRoot "onyx_receipts.json"
Set-Content -Path $receiptsPath -Value $receiptsJson -Encoding UTF8

Write-Host "`n=== CLEAN JSON RECEIPTS (saved to $receiptsPath) ===" -ForegroundColor Cyan
Write-Host $receiptsJson
