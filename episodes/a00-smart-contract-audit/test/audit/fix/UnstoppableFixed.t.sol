// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test, console} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../../src/DamnValuableToken.sol";
import {UnstoppableVaultFixed} from "./UnstoppableVaultFixed.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156.sol";

contract HonestBorrower is IERC3156FlashBorrower {
    function onFlashLoan(address, address token, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        DamnValuableToken(token).approve(msg.sender, amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

contract DepositInLoanAttacker is IERC3156FlashBorrower {
    UnstoppableVaultFixed vault; DamnValuableToken token;
    constructor(UnstoppableVaultFixed v, DamnValuableToken t) { vault = v; token = t; }
    function attack() external {
        vault.flashLoan(this, address(token), token.balanceOf(address(vault)) / 2 - 1, "");
    }
    function onFlashLoan(address, address, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        uint256 own = token.balanceOf(address(this)) - amount;
        token.approve(address(vault), own);
        vault.deposit(own, address(this));
        token.approve(address(vault), amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

contract UnstoppableFixed is Test {
    address deployer = makeAddr("deployer");
    address player = makeAddr("player");
    DamnValuableToken token;
    UnstoppableVaultFixed vault;
    HonestBorrower borrower;

    function setUp() public {
        vm.startPrank(deployer);
        token = new DamnValuableToken();
        vault = new UnstoppableVaultFixed(token, deployer, deployer);
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, deployer);
        token.transfer(player, 10e18);
        vm.stopPrank();
        borrower = new HonestBorrower();
    }

    function test_donationNoLongerBreaksLoans() public {
        vm.prank(player);
        token.transfer(address(vault), 10e18);               // the original one-line attack
        assertTrue(vault.flashLoan(borrower, address(token), 100e18, ""));
        console.log("loan after donation: ok");
    }

    function test_depositInsideLoanReverts() public {
        DepositInLoanAttacker a = new DepositInLoanAttacker(vault, token);
        vm.prank(deployer);
        token.transfer(address(a), 500_000e18);
        vm.expectRevert();
        a.attack();
        console.log("deployer can redeem:", vault.previewRedeem(vault.balanceOf(deployer)) / 1e18);
    }

    function test_feeFreeUpToFullVault() public {
        assertEq(vault.flashFee(address(token), 1_000_000e18 - 1), 0);
        deal(address(token), address(borrower), 0);
        assertTrue(vault.flashLoan(borrower, address(token), 900_000e18, "")); // original charged 5% here
        console.log("900k loan fee-free: ok");
    }
}
