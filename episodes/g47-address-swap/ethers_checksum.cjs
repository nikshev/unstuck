// g47 — the same address three ways, given to a library that DOES check EIP-55 (ethers 6.13.4).
const { getAddress, version } = require('ethers');
console.log(`ethers ${version}`);
const tests = {
  'correct checksum   ': '0x70997970C51812dc3A010C7d01b50e0d17dc79C8',
  'one letter re-cased': '0x70997970c51812dc3A010C7d01b50e0d17dc79C8',
  'all lowercase      ': '0x70997970c51812dc3a010c7d01b50e0d17dc79c8',
};
for (const [k, a] of Object.entries(tests)) {
  console.log(`${k}  ${a}`);
  try { console.log(`    -> accepted as ${getAddress(a)}`); }
  catch (e) { console.log(`    -> REJECTED: ${e.shortMessage || e.message}`); }
}
