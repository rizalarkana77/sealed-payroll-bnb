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
  Live FHE demo transactions are still pending: the SDK encrypt run timed out
  with no transaction sent (pool handle zero, paymentCount 0, verified by RPC).
- Amounts are testnet payroll credits, not custody of real cUSDT. Roadmap:
  settle balances through ERC-7984 cUSDCMock `confidentialTransfer`, batch
  payroll runs, employee self-service decryption in the frontend via the
  Zama SDK.

## AI disclosure
Built with AI assistance (Muse) for code, tests and docs; design and all
claims verified by running the test suite. Based on the official
zama-ai/fhevm-hardhat-template.
