// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {DamnValuableToken} from "../../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../../src/unstoppable/UnstoppableVault.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156.sol";

contract EBorrower is IERC3156FlashBorrower {
    function onFlashLoan(address, address token, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        DamnValuableToken(token).approve(msg.sender, amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

/// This contract IS the attacker: it holds 10 DVT and its public functions are everything it can do.
contract UnstoppableEchidna {
    DamnValuableToken token; UnstoppableVault vault; EBorrower borrower; address owner = address(0xBEEF);

    constructor() {
        token = new DamnValuableToken();
        vault = new UnstoppableVault(token, owner, owner);
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, owner);
        borrower = new EBorrower();
        token.transfer(address(borrower), 1_000_000e18);   // enough to pay any fee
        // we keep 10 DVT as the attacker; burn the rest to a dead address
        token.transfer(address(0xdead), token.balanceOf(address(this)) - 10e18);
    }

    function deposit(uint256 a) external { a = a % (token.balanceOf(address(this)) + 1); token.approve(address(vault), a); vault.deposit(a, address(this)); }
    function withdraw(uint256 a) external { vault.withdraw(a % (vault.maxWithdraw(address(this)) + 1), address(this), address(this)); }
    function redeem(uint256 s) external { vault.redeem(s % (vault.balanceOf(address(this)) + 1), address(this), address(this)); }
    function transfer(uint256 a, address to) external { token.transfer(to, a % (token.balanceOf(address(this)) + 1)); }

    /// The vault's promise: a flash loan of 100 DVT always works.
    function echidna_flashLoanAlwaysWorks() external returns (bool) {
        try vault.flashLoan(borrower, address(token), 100e18, "") returns (bool ok) { return ok; } catch { return false; }
    }
}
