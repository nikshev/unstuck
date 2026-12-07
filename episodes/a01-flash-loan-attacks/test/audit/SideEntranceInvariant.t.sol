// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {SideEntranceLenderPool} from
    "../../src/side-entrance/SideEntranceLenderPool.sol";
import {SideEntranceLenderPoolFixed} from
    "./fix/SideEntranceLenderPoolFixed.sol";

// what both pools (the original and our fix) expose
interface ISidePool {
    function deposit() external payable;
    function withdraw() external;
    function flashLoan(uint256 amount) external;
    function balances(address) external view returns (uint256);
}

// naive: the attacker (1 ether) borrows like an honest borrower
// and simply sends the ether back
contract NaiveSideHandler is Test {
    ISidePool pool;
    constructor(ISidePool p) payable { pool = p; }

    function deposit(uint256 a) external {
        a = bound(a, 0, address(this).balance);
        pool.deposit{value: a}();
    }
    function withdraw() external { pool.withdraw(); }
    function flashLoan(uint256 a) external {
        pool.flashLoan(bound(a, 0, address(pool).balance));
    }
    function execute() external payable {
        require(msg.sender == address(pool));     // only the pool calls back
        (bool ok,) = address(pool).call{value: msg.value}("");   // send back
        require(ok, "send back failed");
    }
    receive() external payable {}
}
// structured: inside the loan the borrower may do what the player can do,
// send back, deposit or withdraw; the fuzzer picks which
contract StructuredSideHandler is Test {
    ISidePool pool;
    uint8 action;
    constructor(ISidePool p) payable { pool = p; }

    function deposit(uint256 a) external {
        a = bound(a, 0, address(this).balance);
        pool.deposit{value: a}();
    }
    function withdraw() external { pool.withdraw(); }
    function flashLoan(uint256 a, uint8 act) external {
        action = act % 3;
        pool.flashLoan(bound(a, 0, address(pool).balance));
    }
    function execute() external payable {
        require(msg.sender == address(pool));     // only the pool calls back
        if (action == 1) { pool.deposit{value: msg.value}(); return; }
        if (action == 2) pool.withdraw();     // take own deposit out
        (bool ok,) = address(pool).call{value: msg.value}("");   // send back
        require(ok, "send back failed");
    }
    receive() external payable {}
}
abstract contract SideBase is Test {
    ISidePool pool;
    function _pool() internal virtual returns (ISidePool);
    function _handler() internal virtual returns (address);

    function setUp() public {
        pool = _pool();
        pool.deposit{value: 1000 ether}();    // we are the honest depositor
        targetContract(_handler());
    }

    // the promise: the depositor's 1000 ether is always in the pool
    function invariant_depositorEthStaysInPool() public view {
        assertGe(address(pool).balance, pool.balances(address(this)),
                 "depositor's ETH left the pool");
    }
}

contract SideNaive is SideBase {
    function _pool() internal override returns (ISidePool) {
        return ISidePool(address(new SideEntranceLenderPool()));
    }
    function _handler() internal override returns (address) {
        return address(new NaiveSideHandler{value: 1 ether}(pool));
    }
}

contract SideStructured is SideBase {
    function _pool() internal override returns (ISidePool) {
        return ISidePool(address(new SideEntranceLenderPool()));
    }
    function _handler() internal override returns (address) {
        return address(new StructuredSideHandler{value: 1 ether}(pool));
    }
}

contract SideFixedStructured is SideBase {
    function _pool() internal override returns (ISidePool) {
        return ISidePool(payable(address(new SideEntranceLenderPoolFixed())));
    }
    function _handler() internal override returns (address) {
        return address(new StructuredSideHandler{value: 1 ether}(pool));
    }
}
