// g47 — an identicon is drawn from ALL 40 characters, so matching ends don't help a look-alike.
// Renders the real 1,155 WBTC pair (genuine vs look-alike)
// with ethereum-blockies-base64 1.0.2 (MyCrypto's identicon library).
const fs = require('fs');
const makeBlockie = require('ethereum-blockies-base64');
const out = process.argv[2] || '.';
const pair = {
  genuine:   '0xd9A1b0B1e1aE382DbDc898Ea68012FfcB2853a91',
  lookalike: '0xd9A1C3788D81257612E2581A6ea0aDa244853a91',
};
for (const [name, addr] of Object.entries(pair)) {
  const png = Buffer.from(makeBlockie(addr).split(',')[1], 'base64');
  fs.writeFileSync(`${out}/blockie_${name}.png`, png);
  const same = makeBlockie(addr) === makeBlockie(addr.toLowerCase());
  console.log(`${name.padEnd(9)} ${addr}  -> ${out}/blockie_${name}.png`);
  console.log(`          same icon for the all-lowercase form: ${same}`);
}
console.log('icons identical:', makeBlockie(pair.genuine) === makeBlockie(pair.lookalike));
