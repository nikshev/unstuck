// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test, console} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../../src/unstoppable/UnstoppableVault.sol";
import {UnstoppableMonitor} from "../../../src/unstoppable/UnstoppableMonitor.sol";
import {UnstoppableVaultFixed} from "./UnstoppableVaultFixed.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156.sol";

interface IFeeVault { function flashFee(address, uint256) external view returns (uint256); }

/// A polite ERC-3156 borrower: asks the lender for the fee inside the callback.
contract AsksFeeInside is IERC3156FlashBorrower {
    function onFlashLoan(address, address token, uint256 amount, uint256, bytes calldata) external returns (bytes32) {
        uint256 fee = IFeeVault(msg.sender).flashFee(token, amount);
        DamnValuableToken(token).approve(msg.sender, amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

contract ClaudeFindingsOnFix is Test {
    address deployer = makeAddr("deployer");

    /// Claude on the fix (4/6): the view functions revert inside the callback — a side effect of FIX 2.
    function test_viewsRevertInsideLoan_fixedOnly() public {
        vm.startPrank(deployer);
        DamnValuableToken token = new DamnValuableToken();
        UnstoppableVault orig = new UnstoppableVault(token, deployer, deployer);
        UnstoppableVaultFixed fixd = new UnstoppableVaultFixed(token, deployer, deployer);
        token.approve(address(orig), 1_000_000e18); orig.deposit(1_000_000e18, deployer);
        token.approve(address(fixd), 1_000_000e18); fixd.deposit(1_000_000e18, deployer);
        vm.stopPrank();
        AsksFeeInside b = new AsksFeeInside();

        assertTrue(orig.flashLoan(b, address(token), 100e18, ""));
        console.log("original: flashFee inside the callback works");
        vm.expectRevert(bytes4(keccak256("Reentrancy()")));
        fixd.flashLoan(b, address(token), 100e18, "");
        console.log("fixed:    flashFee inside the callback reverts with Reentrancy()");
    }

    /// Claude on the fix (4/6), also true of the ORIGINAL: after 30 days the loan costs a fee,
    /// the monitor rejects any fee, so its routine check pauses the vault and hands it over.
    function test_monitorPausesVaultAfterGracePeriod_original() public {
        vm.startPrank(deployer);
        DamnValuableToken token = new DamnValuableToken();
        UnstoppableVault vault = new UnstoppableVault(token, deployer, deployer);
        token.approve(address(vault), 1_000_000e18); vault.deposit(1_000_000e18, deployer);
        UnstoppableMonitor monitor = new UnstoppableMonitor(address(vault));
        vault.transferOwnership(address(monitor));
        vm.warp(block.timestamp + 31 days);
        monitor.checkFlashLoan(100e18);
        vm.stopPrank();
        assertTrue(vault.paused());
        assertEq(vault.owner(), deployer);
        console.log("day 31, nobody attacked: vault paused =", vault.paused());
    }

    /// Claude on the fix (6/6, all 'high'): first-depositor share inflation.
    /// Empty vault: real. Our vault starts with 1,000,000 inside: the same trick does nothing.
    function test_inflation_emptyVaultVsSeeded() public {
        address attacker = makeAddr("attacker"); address victim = makeAddr("victim");
        for (uint256 seeded; seeded < 2; seeded++) {
            vm.startPrank(deployer);
            DamnValuableToken token = new DamnValuableToken();
            UnstoppableVaultFixed vault = new UnstoppableVaultFixed(token, deployer, deployer);
            if (seeded == 1) { token.approve(address(vault), 1_000_000e18); vault.deposit(1_000_000e18, deployer); }
            token.transfer(attacker, 10e18 + 1); token.transfer(victim, 15e18);
            vm.stopPrank();

            vm.startPrank(attacker);                       // 1 wei deposit, then donate 10 DVT
            token.approve(address(vault), 1); vault.deposit(1, attacker);
            token.transfer(address(vault), 10e18);
            vm.stopPrank();
            vm.startPrank(victim);                          // victim deposits 15 DVT
            token.approve(address(vault), 15e18); vault.deposit(15e18, victim);
            vm.stopPrank();

            uint256 v = vault.previewRedeem(vault.balanceOf(victim));
            console.log(seeded == 1 ? "seeded vault, victim can redeem (wei):" : "empty vault,  victim can redeem (wei):", v);
            if (seeded == 0) assertLt(v, 15e18); else assertGe(v, 15e18 - 1e18);
        }
    }
}
