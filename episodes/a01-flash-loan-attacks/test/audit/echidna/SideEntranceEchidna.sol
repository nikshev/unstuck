// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {SideEntranceLenderPool} from "../../../src/side-entrance/SideEntranceLenderPool.sol";
import {SideEntranceLenderPoolFixed} from "../fix/SideEntranceLenderPoolFixed.sol";

interface IHevm { function deal(address, uint256) external; }

interface ISidePoolE {
    function deposit() external payable;
    function withdraw() external;
    function flashLoan(uint256 amount) external;
    function balances(address) external view returns (uint256);
}

/// The honest depositor: puts 1000 ETH in and never touches it again.
contract Depositor { constructor(ISidePoolE p) payable { p.deposit{value: msg.value}(); } }

/// The fuzzed contract IS the attacker (1 ETH). Same actions as the Foundry handlers.
abstract contract SideEchidnaBase {
    IHevm constant hevm = IHevm(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    ISidePoolE pool; Depositor depositor; uint8 action;
    function _pool() internal virtual returns (ISidePoolE);
    function _structured() internal pure virtual returns (bool);
    constructor() {
        hevm.deal(address(this), 1001 ether);
        pool = _pool();
        depositor = new Depositor{value: 1000 ether}(pool);
    }
    function deposit(uint256 a) external { pool.deposit{value: a % (address(this).balance + 1)}(); }
    function withdraw() external { pool.withdraw(); }
    function flashLoan(uint256 a, uint8 act) external {
        action = _structured() ? act % 3 : 0;            // naive: the borrower only ever sends the ETH back
        pool.flashLoan(a % (address(pool).balance + 1));
    }
    function execute() external payable {
        require(msg.sender == address(pool));
        if (action == 1) { pool.deposit{value: msg.value}(); return; }
        if (action == 2) pool.withdraw();
        (bool ok,) = address(pool).call{value: msg.value}("");
        require(ok);
    }
    receive() external payable {}
    /// The honest depositor's 1000 ETH is always in the pool.
    function echidna_depositorEthStaysInPool() external view returns (bool) {
        return address(pool).balance >= pool.balances(address(depositor));
    }
}

contract SideNaiveE is SideEchidnaBase {
    function _pool() internal override returns (ISidePoolE) { return ISidePoolE(address(new SideEntranceLenderPool())); }
    function _structured() internal pure override returns (bool) { return false; }
}
contract SideStructuredE is SideEchidnaBase {
    function _pool() internal override returns (ISidePoolE) { return ISidePoolE(address(new SideEntranceLenderPool())); }
    function _structured() internal pure override returns (bool) { return true; }
}
contract SideFixedE is SideEchidnaBase {
    function _pool() internal override returns (ISidePoolE) { return ISidePoolE(payable(address(new SideEntranceLenderPoolFixed()))); }
    function _structured() internal pure override returns (bool) { return true; }
}
