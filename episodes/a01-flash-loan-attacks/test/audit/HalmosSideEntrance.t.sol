// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {SideEntranceLenderPool} from "../../src/side-entrance/SideEntranceLenderPool.sol";
import {SideEntranceLenderPoolFixed} from "./fix/SideEntranceLenderPoolFixed.sol";
import {ISidePool, StructuredSideHandler} from "./SideEntranceInvariant.t.sol";

/// Attacker for the narrow check: one loan, the callback does action 0/1/2, then a withdraw.
contract SideAttacker {
    ISidePool pool; uint8 action;
    constructor(ISidePool p) payable { pool = p; }
    function go(uint256 amount, uint8 act) external { action = act; pool.flashLoan(amount); pool.withdraw(); }
    function execute() external payable {
        if (action == 1) { pool.deposit{value: msg.value}(); return; }
        if (action == 2) pool.withdraw();
        (bool ok,) = address(pool).call{value: msg.value}("");
        require(ok);
    }
    receive() external payable {}
}

abstract contract HalmosSideBase is Test {
    ISidePool pool;
    function _pool() internal virtual returns (ISidePool);
    function setUp() public {
        pool = _pool();
        vm.deal(address(this), 1002 ether);          // 1000 deposit + 1 handler + 1 attacker
        pool.deposit{value: 1000 ether}();           // this test contract = the honest depositor (concrete address)
        targetContract(address(new StructuredSideHandler{value: 1 ether}(pool)));
    }
    /// Narrow: for ANY loan amount and ANY callback action, the depositor's ETH stays in the pool.
    function check_depositorEthStaysInPool(uint256 amount, uint8 act) public {
        vm.assume(act < 3);
        SideAttacker a = new SideAttacker{value: 1 ether}(pool);
        try a.go(amount, act) {} catch {}
        assert(address(pool).balance >= pool.balances(address(this)));
    }
    /// Invariant mode: the same promise over sequences of handler calls.
    function invariant_depositorEthStaysInPool() public view {
        assertGe(address(pool).balance, pool.balances(address(this)));
    }
}

contract HalmosSideOriginal is HalmosSideBase {
    function _pool() internal override returns (ISidePool) { return ISidePool(address(new SideEntranceLenderPool())); }
}
contract HalmosSideFixed is HalmosSideBase {
    function _pool() internal override returns (ISidePool) { return ISidePool(payable(address(new SideEntranceLenderPoolFixed()))); }
}
