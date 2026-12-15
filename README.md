# SealedPayroll — confidential payroll with an encrypted budget guard

**BNB Privacy Hackathon · Zama track (Confidential Onchain Finance)**

A company cannot pay salaries everyone can read. SealedPayroll keeps every
amount — salaries, employee balances, the remaining pool, total paid — as
Zama FHE ciphertexts (`euint64`) on BNB Smart Chain testnet (chain 97),
while the contract still enforces the budget.

## The idea that needs FHE
Budget checks normally leak: if `pay()` reverts when a salary exceeds the
pool, anyone watching reverts learns the budget was smaller than that salary.
SealedPayroll computes the check **on ciphertext**:

```solidity
ebool affordable = FHE.le(salary, _pool);
euint64 paid = FHE.select(affordable, salary, FHE.asEuint64(0));
```

An over-budget payment pays exactly 0 — same code path, no revert, no leak.
If the data were public this product would be pointless; confidentiality is
the mechanism, not a feature.

## Confidentiality design
| Data | Visibility |
|---|---|
| Salaries, balances, pool, total paid | FHE ciphertexts |
| Addresses, timing, payment count | Public (same as Zama confidential tokens) |
| Decrypt rights | Employee: own balance. Employer: pool/totals/balances. Auditor: one balance, only after `grantAuditor` (selective disclosure, no custody) |

## Run it
```bash
npm install
npm test          # FHEVM mock: fund 10,000; pay 3,000 + 2,500;
                  # over-budget 9,999 pays 0 without reverting; auditor grant
```
Deploy to BSC testnet (needs tBNB):
```bash
DEPLOYER_PRIVATE_KEY=0x... npx hardhat run --network bscTestnet scripts/deploy.ts
```
`ZamaBscConfig` in `@fhevm/solidity` 0.14.9 maps chain 97 to the BSC
testnet coprocessor/ACL (verified: `eth_estimateGas` for deployment on
chain 97 succeeds, ~1.69M gas). Frontend: open `frontend/index.html`.

## Status / honesty
- Contract + tests: **done, 2/2 passing** (encrypted pay, silent over-budget
  zero, auditor grant, access control).
- BSC testnet deployment: **live** at `0xcba7455ff2a8aaefbe8acd691808a3fbc364b4b9`
  (chain 97, deploy tx `0xe73265a031a9958b14151768ce46c2d3496d5edf68893b201739b50dd1621e4d`,
  block 148659283, employer `0x51aA7fB159723b12fE0159c7597f9228070e8A74`).
  Live FHE demo: **done** (16 Dec 2026, all receipts success, verified by RPC):
  fund encrypted 10,000 `0x1d64b5ca4340841eae04f3033dffc05596140024323ac0c3df2ae941cc044c64`
  (block 148706480); pay encrypted 3,000
  `0x5761c377c19f21fab50c4abd8854dd196c37684c3f74a6dff8317511128fec10`
  (block 148706520); over-budget encrypted 9,999
  `0x3b46631a63cddd3eb0dea53358612eda6b0e9b899816776823e913e93aea37df`
  (block 148706552, success without revert — the budget guard pays 0 on
  ciphertext). State after: paymentCount 2, employeeCount 1, pool handle
  `0x67e3494dfbd225b9748060a48c4da1112c5f3243caff00000000000000610500`.
  Hashes also in `demo-txs.json`.
- Amounts are testnet payroll credits, not custody of real cUSDT. Roadmap:
  settle balances through ERC-7984 cUSDCMock `confidentialTransfer`, batch
  payroll runs, employee self-service decryption in the frontend via the
  Zama SDK.

## AI disclosure
Built with AI assistance (Muse) for code, tests and docs; design and all
claims verified by running the test suite. Based on the official
zama-ai/fhevm-hardhat-template.
