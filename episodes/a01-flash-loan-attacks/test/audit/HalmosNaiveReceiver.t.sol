// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156FlashBorrower.sol";
import {WETH} from "solmate/tokens/WETH.sol";
import {NaiveReceiverPool} from "../../src/naive-receiver/NaiveReceiverPool.sol";
import {FlashLoanReceiver} from "../../src/naive-receiver/FlashLoanReceiver.sol";
import {BasicForwarder} from "../../src/naive-receiver/BasicForwarder.sol";
import {NaiveReceiverPoolFixed} from "./fix/NaiveReceiverPoolFixed.sol";
import {FlashLoanReceiverFixed} from "./fix/FlashLoanReceiverFixed.sol";
import {INRPool, StructuredNRHandler} from "./NaiveReceiverInvariant.t.sol";

/// Halmos: all addresses concrete (makeAddr() is symbolic in Halmos and may alias a contract).
abstract contract HalmosNRBase is Test {
    WETH weth; BasicForwarder forwarder; INRPool pool; address receiver; StructuredNRHandler handler;
    address deployer = address(this);
    function _deploy() internal virtual;
    function setUp() public {
        vm.deal(address(this), 1020 ether);
        weth = new WETH();
        forwarder = new BasicForwarder();
        _deploy();
        handler = new StructuredNRHandler(pool, weth, forwarder);
        vm.deal(address(handler), 10 ether);
        vm.prank(address(handler)); weth.deposit{value: 5 ether}();
        targetContract(address(handler));
        // vm.addr() is SYMBOLIC in Halmos (uninterpreted f_vmaddr) and may alias any address -> pin the player down
        address player = vm.addr(0xA11CE);
        vm.assume(player != deployer && player != receiver && player != address(pool) && player != address(handler)
            && player != address(weth) && player != address(forwarder));
    }
    /// Narrow 1: a loan for ANY receiver address and ANY amount leaves the sample receiver's WETH alone.
    function check_loanForAnyReceiver(address r, uint256 amount) public {
        vm.prank(address(0x1337));
        try pool.flashLoan(IERC3156FlashBorrower(r), address(weth), amount, "") {} catch {}
        assert(weth.balanceOf(receiver) >= 10e18);
    }
    /// Narrow 2: ANY withdraw shape (direct / forwarder / multicall / forwarder+multicall) with ANY appended address
    /// leaves the deployer's deposit alone.
    function check_withdrawAnyShape(uint8 shape, uint256 amount, address suffix) public {
        try handler.withdrawShaped(shape, amount, suffix) {} catch {}
        assert(pool.deposits(deployer) >= 1000e18);
    }
    function invariant_receiverKeepsItsWeth() public view { assertGe(weth.balanceOf(receiver), 10e18); }
    function invariant_deployerKeepsDeposit() public view { assertGe(pool.deposits(deployer), 1000e18); }
}

contract HalmosNROriginal is HalmosNRBase {
    function _deploy() internal override {
        pool = INRPool(address(new NaiveReceiverPool{value: 1000e18}(address(forwarder), payable(weth), deployer)));
        receiver = address(new FlashLoanReceiver(address(pool)));
        weth.deposit{value: 10e18}(); weth.transfer(receiver, 10e18);
    }
}
contract HalmosNRFixed is HalmosNRBase {
    function _deploy() internal override {
        pool = INRPool(address(new NaiveReceiverPoolFixed{value: 1000e18}(address(forwarder), payable(weth), deployer)));
        receiver = address(new FlashLoanReceiverFixed(address(pool)));
        weth.deposit{value: 10e18}(); weth.transfer(receiver, 10e18);
    }
}
