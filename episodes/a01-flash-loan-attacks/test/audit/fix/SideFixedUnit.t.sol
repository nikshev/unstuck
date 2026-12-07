// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {SideEntranceLenderPool} from
    "../../../src/side-entrance/SideEntranceLenderPool.sol";
import {SideEntranceLenderPoolFixed} from "./SideEntranceLenderPoolFixed.sol";
import {ISidePool, NaiveSideHandler, StructuredSideHandler} from
    "../SideEntranceInvariant.t.sol";

// the fix, one test per claim
contract SideFixedUnit is Test {
    // a borrower that sends the ether back still gets its loan
    function test_fixedLoanStillWorks() public {
        SideEntranceLenderPoolFixed p = new SideEntranceLenderPoolFixed();
        p.deposit{value: 1000 ether}();
        NaiveSideHandler h =
            new NaiveSideHandler{value: 1 ether}(ISidePool(address(p)));
        h.flashLoan(1000 ether);       // execute() sends it back via receive()
        assertEq(address(p).balance, 1000 ether);
    }
    // a deposit inside the loan is refused
    function test_fixedDepositInsideLoanReverts() public {
        SideEntranceLenderPoolFixed p = new SideEntranceLenderPoolFixed();
        p.deposit{value: 1000 ether}();
        StructuredSideHandler h =
            new StructuredSideHandler{value: 1 ether}(ISidePool(address(p)));
        vm.expectRevert(SideEntranceLenderPoolFixed.LoanInProgress.selector);
        h.flashLoan(1000 ether, 1);
    }
    // the original pool has no receive(): deposit() is the ONLY way back
    function test_originalSendBackReverts() public {
        SideEntranceLenderPool p = new SideEntranceLenderPool();
        p.deposit{value: 1000 ether}();
        NaiveSideHandler h =
            new NaiveSideHandler{value: 1 ether}(ISidePool(address(p)));
        vm.expectRevert("send back failed");
        h.flashLoan(1);
    }
}
