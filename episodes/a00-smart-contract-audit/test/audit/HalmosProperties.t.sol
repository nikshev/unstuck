// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../src/unstoppable/UnstoppableVault.sol";
import {UnstoppableVaultFixed} from "./fix/UnstoppableVaultFixed.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156.sol";
import {Borrower} from "./UnstoppableInvariant.t.sol";
import {IVault} from "./AuditProperties.t.sol";

/// Narrow question for the solver: borrow ANY amount, deposit ANY amount of our own 10 DVT inside the callback.
contract HAttacker is IERC3156FlashBorrower {
    DamnValuableToken token; IVault vault; uint256 dep;
    constructor(DamnValuableToken t, IVault v) { token = t; vault = v; }
    function go(uint256 borrow, uint256 d) external { dep = d; vault.flashLoan(this, address(token), borrow, ""); }
    function onFlashLoan(address, address, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        token.approve(address(vault), dep);
        vault.deposit(dep, address(this));
        token.approve(address(vault), amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

abstract contract HalmosBase is Test {
    DamnValuableToken token; IVault vault; HAttacker attacker; Borrower borrower;
    address player = address(0x1337);
    function _vault(DamnValuableToken t) internal virtual returns (IVault);
    function setUp() public {
        token = new DamnValuableToken();
        vault = _vault(token);
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, address(this));
        attacker = new HAttacker(token, vault);
        token.transfer(address(attacker), 10e18);
        token.transfer(player, 10e18);
        borrower = new Borrower();
        token.transfer(address(borrower), 1_000_000e18);
    }
    /// For ANY loan size and ANY deposit inside the callback, the depositor keeps 1,000,000.
    function check_depositInsideLoanKeepsDepositor(uint256 borrow, uint256 d) public {
        vm.assume(borrow > 0 && borrow <= 1_000_000e18);
        vm.assume(d > 0 && d <= 10e18);
        try attacker.go(borrow, d) {} catch {}
        assert(vault.previewRedeem(vault.balanceOf(address(this))) >= 1_000_000e18);
    }
}

contract HalmosTheftOriginal is HalmosBase {
    function _vault(DamnValuableToken t) internal override returns (IVault) {
        return IVault(address(new UnstoppableVault(t, address(this), address(this))));
    }
}

contract HalmosFixed is HalmosBase {
    function _vault(DamnValuableToken t) internal override returns (IVault) {
        return IVault(address(new UnstoppableVaultFixed(t, address(this), address(this))));
    }
    /// Same DoS question as before, now on the fixed vault.
    function check_transferNeverBreaksLoans(uint256 amount, address to) public {
        vm.assume(amount <= 10e18);
        vm.prank(player); token.transfer(to, amount);
        (bool ok,) = address(vault).call(abi.encodeCall(vault.flashLoan, (borrower, address(token), 100e18, "")));
        assert(ok);
    }
}
