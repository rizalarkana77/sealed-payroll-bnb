import { network } from 'hardhat';
const { viem } = await network.create('bscTestnet');
const p = await viem.deployContract('SealedPayroll');
console.log('SealedPayroll', p.address);
