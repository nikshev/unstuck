// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {DamnValuableToken} from "../../../src/DamnValuableToken.sol";
import {TrusterLenderPool} from "../../../src/truster/TrusterLenderPool.sol";

/// Naive: the attacker passes ANY target and ANY bytes to the pool.
contract TrusterEchidna {
    DamnValuableToken token; TrusterLenderPool pool;
    constructor() { token = new DamnValuableToken(); pool = new TrusterLenderPool(token); token.transfer(address(pool), 1_000_000e18); }
    function flashLoan(uint256 amount, address target, bytes calldata data) external {
        pool.flashLoan(amount % (token.balanceOf(address(pool)) + 1), address(pool), target, data);
    }
    function pull(uint256 a) external { token.transferFrom(address(pool), address(this), a % 1_000_001e18); }
    function echidna_poolKeepsItsTokens() external view returns (bool) { return token.balanceOf(address(pool)) == 1_000_000e18; }
}
