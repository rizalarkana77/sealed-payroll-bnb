import assert from 'node:assert/strict';
import { describe, it } from 'node:test';
import { network } from 'hardhat';

void describe('SealedPayroll', async function () {
  const conn = await network.create();
  const { fhevm, viem } = conn;
  const syncTime = async () => { const t = await viem.getTestClient(); await t.increaseTime({ seconds: 3600 }); await t.mine({ blocks: 1 }); };
  const [employer, alice, bob, auditor] = await viem.getWalletClients();
  const enc = (c: `0x${string}`, v: bigint) =>
    fhevm.helpers.encryptUint64({ value: v, contractAddress: c, userAddress: employer.account.address });
  const dec = (c: `0x${string}`, h: `0x${string}`, u: string) =>
    fhevm.helpers.decryptUint64({ euint64: h, contractAddress: c, userAddress: u });

  void it('pays encrypted salaries and silently zeroes over-budget pay', async function () {
    const p = await viem.deployContract('SealedPayroll');
    let e = await enc(p.address, 10000n);
    await p.write.fund([e.externalEuint64, e.inputProof]);
    e = await enc(p.address, 3000n);
    await p.write.pay([alice.account.address, e.externalEuint64, e.inputProof]);
    e = await enc(p.address, 2500n);
    await p.write.pay([bob.account.address, e.externalEuint64, e.inputProof]);
    // 9999 > remaining 4500: must NOT revert, must pay exactly 0
    e = await enc(p.address, 9999n);
    await p.write.pay([alice.account.address, e.externalEuint64, e.inputProof]);

    await syncTime();
    assert.equal(await dec(p.address, await p.read.balanceOf([alice.account.address]), alice.account.address), 3000n);
    assert.equal(await dec(p.address, await p.read.balanceOf([bob.account.address]), bob.account.address), 2500n);
    assert.equal(await dec(p.address, await p.read.pool(), employer.account.address), 4500n);
    assert.equal(await dec(p.address, await p.read.totalPaid(), employer.account.address), 5500n);
    assert.equal(await p.read.employeeCount(), 2n);
    assert.equal(await p.read.paymentCount(), 3n);

    // selective disclosure: auditor can decrypt alice only after grant
    await p.write.grantAuditor([alice.account.address, auditor.account.address]);
    assert.equal(await dec(p.address, await p.read.balanceOf([alice.account.address]), auditor.account.address), 3000n);
  });

  void it('rejects non-employer funding', async function () {
    const p = await viem.deployContract('SealedPayroll');
    const e = await fhevm.helpers.encryptUint64({ value: 1n, contractAddress: p.address, userAddress: alice.account.address });
    await assert.rejects(p.write.fund([e.externalEuint64, e.inputProof], { account: alice.account }));
  });
});
