// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../src/unstoppable/UnstoppableVault.sol";
import {UnstoppableVaultFixed} from "./fix/UnstoppableVaultFixed.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156.sol";
import {Borrower} from "./UnstoppableInvariant.t.sol";

/// What both vaults (original and fixed) expose.
interface IVault {
    function flashLoan(IERC3156FlashBorrower, address, uint256, bytes calldata) external returns (bool);
    function deposit(uint256, address) external returns (uint256);
    function withdraw(uint256, address, address) external returns (uint256);
    function redeem(uint256, address, address) external returns (uint256);
    function maxWithdraw(address) external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function previewRedeem(uint256) external view returns (uint256);
}

/// The attacker: holds the player's 10 DVT. Everything the player can do — and, inside a flash loan,
/// the callback may do the same things with the player's OWN tokens (the borrowed ones must go back).
contract AttackerHandler is Test, IERC3156FlashBorrower {
    DamnValuableToken token; IVault vault;
    uint8 pendingAction; uint256 pendingX;
    constructor(DamnValuableToken t, IVault v) { token = t; vault = v; }

    function deposit(uint256 a) public { uint256 b = token.balanceOf(address(this)); if (b == 0) return; a = bound(a, 1, b); token.approve(address(vault), a); vault.deposit(a, address(this)); }
    function withdraw(uint256 a) public { uint256 m = vault.maxWithdraw(address(this)); if (m == 0) return; vault.withdraw(bound(a, 1, m), address(this), address(this)); }
    function redeem(uint256 s) public { uint256 m = vault.balanceOf(address(this)); if (m == 0) return; vault.redeem(bound(s, 1, m), address(this), address(this)); }
    function transfer(uint256 a, address to) public { uint256 b = token.balanceOf(address(this)); if (b == 0) return; token.transfer(to, bound(a, 1, b)); }

    /// Take a flash loan; inside the callback do nothing / deposit / withdraw / redeem.
    function flashLoan(uint256 amount, uint8 action, uint256 x) external {
        amount = bound(amount, 1, token.balanceOf(address(vault)));
        pendingAction = action % 4; pendingX = x;
        vault.flashLoan(this, address(token), amount, "");
    }

    function onFlashLoan(address, address, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        require(msg.sender == address(vault));
        uint256 own = token.balanceOf(address(this)) - amount;
        if (pendingAction == 1 && own > 0) { uint256 a = bound(pendingX, 1, own); token.approve(address(vault), a); vault.deposit(a, address(this)); }
        else if (pendingAction == 2) withdraw(pendingX);
        else if (pendingAction == 3) redeem(pendingX);
        token.approve(address(vault), amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

abstract contract PropertiesBase is Test {
    DamnValuableToken token; IVault vault; Borrower borrower; AttackerHandler handler;
    function _vault(DamnValuableToken t) internal virtual returns (IVault);

    function setUp() public {
        token = new DamnValuableToken();
        vault = _vault(token);
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, address(this));          // this test contract = the honest depositor
        borrower = new Borrower();
        handler = new AttackerHandler(token, vault);
        token.transfer(address(handler), 10e18);
        targetContract(address(handler));
    }

    /// Property 2 (the theft): the honest depositor can always take out at least what they put in.
    function invariant_depositorKeepsValue() public view {
        assertGe(vault.previewRedeem(vault.balanceOf(address(this))), 1_000_000e18, "depositor lost tokens");
    }
}

/// Original vault, theft property only — does a fuzzer find Claude's bug once told what to look for?
contract TheftOriginal is PropertiesBase {
    function _vault(DamnValuableToken t) internal override returns (IVault) {
        return IVault(address(new UnstoppableVault(t, address(this), address(this))));
    }
}

/// Fixed vault, BOTH properties.
contract FixedBothProperties is PropertiesBase {
    function _vault(DamnValuableToken t) internal override returns (IVault) {
        return IVault(address(new UnstoppableVaultFixed(t, address(this), address(this))));
    }
    /// Property 1 (the DoS): a 100 DVT flash loan always works.
    function invariant_flashLoanAlwaysWorks() public {
        (bool ok,) = address(vault).call(abi.encodeCall(vault.flashLoan, (borrower, address(token), 100e18, "")));
        assertTrue(ok, "flash loan stopped working");
    }
}
