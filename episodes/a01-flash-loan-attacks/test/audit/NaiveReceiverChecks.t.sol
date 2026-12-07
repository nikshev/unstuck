// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {IERC3156FlashBorrower} from
    "@openzeppelin/contracts/interfaces/IERC3156FlashBorrower.sol";
import {NaiveReceiverPoolFixed} from "./fix/NaiveReceiverPoolFixed.sol";
import {FlashLoanReceiverFixed} from "./fix/FlashLoanReceiverFixed.sol";
import {INRPool, StructuredNRHandler, NRBase, NROriginal} from
    "./NaiveReceiverInvariant.t.sol";

// the fixes keep the honest paths working
contract NRFixedUnit is NRBase {
    function _deploy() internal override {
        pool = INRPool(address(new NaiveReceiverPoolFixed{value: 1000e18}(
            address(forwarder), payable(weth), deployer)));
        receiver = address(new FlashLoanReceiverFixed(address(pool)));
        weth.deposit{value: 10e18}(); weth.transfer(receiver, 10e18);
    }
    function _handler() internal override returns (address) {
        return address(new StructuredNRHandler(pool, weth, forwarder));
    }

    // the receiver's OWNER can still take a loan (and pays the 1 WETH fee)
    function test_ownerLoanWorks() public {
        pool.flashLoan(IERC3156FlashBorrower(receiver), address(weth),
                       100e18, "");
        assertEq(weth.balanceOf(receiver), 9e18);
    }
    // a stranger can no longer start a loan on the receiver's behalf
    function test_strangerLoanReverts() public {
        vm.prank(address(0xBEEF));
        vm.expectRevert(FlashLoanReceiverFixed.NotInitiatedByOwner.selector);
        pool.flashLoan(IERC3156FlashBorrower(receiver), address(weth), 0, "");
    }
    // the player's own deposit can still be withdrawn via forwarder+multicall
    function test_playerMetaTxWithdrawStillWorks() public {
        StructuredNRHandler h = StructuredNRHandler(payable(_handler()));
        address player = vm.addr(0xA11CE);
        vm.deal(player, 3 ether);
        vm.prank(player); pool.deposit{value: 3 ether}();
        vm.deal(address(h), 0);
        h.withdrawShaped(3, 2e18, player);   // suffix = the player himself
        assertEq(pool.deposits(player), 1e18);
        assertEq(weth.balanceOf(address(h)), 2e18);
    }
    // the forged suffix no longer works: the real signer is glued after it
    function test_forgedSuffixFails() public {
        StructuredNRHandler h = StructuredNRHandler(payable(_handler()));
        h.withdrawShaped(3, 1e18, deployer);
        assertEq(pool.deposits(deployer), 1000e18);
        assertEq(weth.balanceOf(address(h)), 0);
    }
}

// sanity checks of the harness itself, on the ORIGINAL code
contract NRHarnessSanity is NROriginal {
    function _handler() internal override returns (address) {
        return address(new StructuredNRHandler(pool, weth, forwarder));
    }
    function test_flashLoanForReceiverDrainsFee() public {
        StructuredNRHandler h = StructuredNRHandler(payable(_handler()));
        h.flashLoanFor(receiver, 0);
        assertEq(weth.balanceOf(receiver), 9e18);
    }
    function test_forgedSuffixStealsOnOriginal() public {
        StructuredNRHandler h = StructuredNRHandler(payable(_handler()));
        h.withdrawShaped(3, 1e18, deployer);
        assertEq(pool.deposits(deployer), 999e18);
        assertEq(weth.balanceOf(address(h)), 1e18);
    }
}

// Halmos counterexamples replayed with concrete numbers in Foundry
contract NRHalmosReplay is NROriginal {
    StructuredNRHandler h;
    function _handler() internal override returns (address) {
        h = new StructuredNRHandler(pool, weth, forwarder);
        return address(h);
    }
    function _replay(uint8 shape, uint256 amount, address suffix)
        internal returns (uint256)
    {
        vm.deal(address(h), 10 ether);
        vm.prank(address(h)); weth.deposit{value: 5 ether}();
        try h.withdrawShaped(shape, amount, suffix) {} catch {}
        return pool.deposits(deployer);
    }
    // Halmos said "forwarder only, suffix 0" steals: it does not
    function test_replay_shape1_suffix0() public {
        assertEq(_replay(1, 0x200000000000000000, address(0)), 1000e18);
    }
    // the real one: forwarder + multicall, suffix = the deployer
    function test_replay_shape3_suffixDeployer() public {
        assertLt(_replay(3, 0x200000000000000000, deployer), 1000e18);
    }
}
