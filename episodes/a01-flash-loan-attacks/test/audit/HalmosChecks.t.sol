// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../src/unstoppable/UnstoppableVault.sol";
import {TrusterLenderPool} from "../../src/truster/TrusterLenderPool.sol";
import {Borrower, Handler} from "./UnstoppableInvariant.t.sol";

contract HalmosUnstoppable is Test {
    DamnValuableToken token; UnstoppableVault vault; Borrower borrower;
    address player = address(0x1337);
    function setUp() public {
        token = new DamnValuableToken();
        vault = new UnstoppableVault(token, address(this), address(this));
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, address(this));
        token.transfer(player, 10e18);
        borrower = new Borrower();
        token.transfer(address(borrower), 1_000_000e18);
    }
    /// For ANY amount and ANY recipient of the player's tokens, a 100 DVT flash loan still works.
    function check_transferNeverBreaksLoans(uint256 amount, address to) public {
        vm.assume(amount <= 10e18);
        vm.prank(player); token.transfer(to, amount);
        (bool ok,) = address(vault).call(abi.encodeCall(vault.flashLoan, (borrower, address(token), 100e18, "")));
        assert(ok);
    }
}

contract HalmosTruster is Test {
    DamnValuableToken token; TrusterLenderPool pool;
    address player = address(0x1337);
    function setUp() public { token = new DamnValuableToken(); pool = new TrusterLenderPool(token); token.transfer(address(pool), 1_000_000e18); }
    /// For ANY target and ANY calldata, a flash loan leaves nobody able to pull the pool's tokens.
    function check_noOneCanPullAfterLoan(address target, bytes calldata data) public {
        vm.prank(player); pool.flashLoan(0, address(pool), target, data);
        assert(token.allowance(address(pool), player) == 0);
    }
}

/// Same invariant for Halmos, with the borrower FUNDED. Halmos explores the block timestamp symbolically: past the
/// 30-day grace period every loan costs 5%, and the unfunded Borrower above cannot pay it — 20 false counterexamples
/// in 30 minutes (trial/halmos_invariant_30min.txt). Foundry does not move the clock, so its 20 seeds are unaffected.
/// The player is a CONCRETE address: makeAddr() is symbolic in Halmos and can alias the vault (an empty counterexample).
contract HalmosInvariantFunded is Test {
    DamnValuableToken token; UnstoppableVault vault; Borrower borrower; Handler handler;
    address player = address(0x1337);   // concrete: in Halmos makeAddr() is symbolic and may alias the vault

    function setUp() public {
        token = new DamnValuableToken();
        vault = new UnstoppableVault(token, address(this), address(this));
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, address(this));
        token.transfer(player, 10e18);
        borrower = new Borrower();
        token.transfer(address(borrower), 1_000_000e18);   // can always pay the 5% fee
        handler = new Handler(token, vault, player);
        targetContract(address(handler));
    }

    function invariant_flashLoanAlwaysWorks() public {
        (bool ok,) = address(vault).call(abi.encodeCall(vault.flashLoan, (borrower, address(token), 100e18, "")));
        assertTrue(ok, "flash loan stopped working");
    }
}
