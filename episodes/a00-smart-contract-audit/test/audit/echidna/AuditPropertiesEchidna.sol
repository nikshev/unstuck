// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {DamnValuableToken} from "../../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../../src/unstoppable/UnstoppableVault.sol";
import {UnstoppableVaultFixed} from "../fix/UnstoppableVaultFixed.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156.sol";
import {EBorrower} from "./UnstoppableEchidna.sol";

interface IVaultE {
    function flashLoan(IERC3156FlashBorrower, address, uint256, bytes calldata) external returns (bool);
    function deposit(uint256, address) external returns (uint256);
    function withdraw(uint256, address, address) external returns (uint256);
    function redeem(uint256, address, address) external returns (uint256);
    function maxWithdraw(address) external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function previewRedeem(uint256) external view returns (uint256);
}

/// This contract IS the attacker (10 DVT) and its own flash-loan borrower.
abstract contract AttackerE is IERC3156FlashBorrower {
    DamnValuableToken token; IVaultE vault; EBorrower borrower;
    address depositor = address(0xBEEF);
    uint8 pendingAction; uint256 pendingX;
    function _vault(DamnValuableToken t) internal virtual returns (IVaultE);

    constructor() {
        token = new DamnValuableToken();
        vault = _vault(token);
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, depositor);
        borrower = new EBorrower();
        token.transfer(address(borrower), 1_000_000e18);
        token.transfer(address(0xdead), token.balanceOf(address(this)) - 10e18);
    }

    function deposit(uint256 a) public { a = a % (token.balanceOf(address(this)) + 1); token.approve(address(vault), a); vault.deposit(a, address(this)); }
    function withdraw(uint256 a) public { vault.withdraw(a % (vault.maxWithdraw(address(this)) + 1), address(this), address(this)); }
    function redeem(uint256 s) public { vault.redeem(s % (vault.balanceOf(address(this)) + 1), address(this), address(this)); }
    function transfer(uint256 a, address to) public { token.transfer(to, a % (token.balanceOf(address(this)) + 1)); }

    /// Take a flash loan; inside the callback do nothing / deposit / withdraw / redeem with OUR OWN tokens.
    function flashLoan(uint256 amount, uint8 action, uint256 x) external {
        amount = 1 + amount % token.balanceOf(address(vault));
        pendingAction = action % 4; pendingX = x;
        vault.flashLoan(this, address(token), amount, "");
    }

    function onFlashLoan(address, address, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        require(msg.sender == address(vault));
        uint256 own = token.balanceOf(address(this)) - amount;
        if (pendingAction == 1) { uint256 a = pendingX % (own + 1); token.approve(address(vault), a); vault.deposit(a, address(this)); }
        else if (pendingAction == 2) withdraw(pendingX);
        else if (pendingAction == 3) redeem(pendingX);
        token.approve(address(vault), amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }

    /// Property 2 (the theft): the honest depositor can always take out at least what they put in.
    function echidna_depositorKeepsValue() external view returns (bool) {
        return vault.previewRedeem(vault.balanceOf(depositor)) >= 1_000_000e18;
    }
}

contract TheftOriginalE is AttackerE {
    function _vault(DamnValuableToken t) internal override returns (IVaultE) {
        return IVaultE(address(new UnstoppableVault(t, address(this), address(this))));
    }
}

contract FixedBothE is AttackerE {
    function _vault(DamnValuableToken t) internal override returns (IVaultE) {
        return IVaultE(address(new UnstoppableVaultFixed(t, address(this), address(this))));
    }
    /// Property 1 (the DoS): a 100 DVT flash loan always works.
    function echidna_flashLoanAlwaysWorks() external returns (bool) {
        try vault.flashLoan(borrower, address(token), 100e18, "") returns (bool ok) { return ok; } catch { return false; }
    }
}
