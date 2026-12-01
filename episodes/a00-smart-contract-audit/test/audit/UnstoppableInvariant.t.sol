// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../src/DamnValuableToken.sol";
import {UnstoppableVault} from "../../src/unstoppable/UnstoppableVault.sol";
import {IERC3156FlashBorrower} from
    "@openzeppelin/contracts/interfaces/IERC3156.sol";

// an honest borrower: takes the loan and pays it back
contract Borrower is IERC3156FlashBorrower {
    function onFlashLoan(address, address token, uint256 amount,
                         uint256 fee, bytes calldata)
        external returns (bytes32)
    {
        DamnValuableToken(token).approve(msg.sender, amount + fee);
        return keccak256("IERC3156FlashBorrower.onFlashLoan");
    }
}

// every button the player, with 10 tokens, can press
contract Handler is Test {
    DamnValuableToken token;
    UnstoppableVault vault;
    address player;

    constructor(DamnValuableToken t, UnstoppableVault v, address p) {
        token = t; vault = v; player = p;
    }

    function deposit(uint256 a) external {
        a = bound(a, 1, token.balanceOf(player));
        vm.startPrank(player);
        token.approve(address(vault), a);
        vault.deposit(a, player);
        vm.stopPrank();
    }

    function withdraw(uint256 a) external {
        a = bound(a, 1, vault.maxWithdraw(player));
        vm.prank(player);
        vault.withdraw(a, player, player);
    }

    function redeem(uint256 s) external {
        s = bound(s, 1, vault.balanceOf(player));
        vm.prank(player);
        vault.redeem(s, player, player);
    }

    function transfer(uint256 a, address to) external {
        a = bound(a, 1, token.balanceOf(player));
        vm.prank(player);
        token.transfer(to, a);
    }
}
contract UnstoppableInvariant is Test {
    DamnValuableToken token;
    UnstoppableVault vault;
    Borrower borrower;
    Handler handler;
    address player = makeAddr("player");

    function setUp() public {
        token = new DamnValuableToken();
        vault = new UnstoppableVault(token, address(this), address(this));
        token.approve(address(vault), 1_000_000e18);
        vault.deposit(1_000_000e18, address(this));
        token.transfer(player, 10e18);
        borrower = new Borrower();
        handler = new Handler(token, vault, player);
        targetContract(address(handler));
    }

    // the promise: a flash loan of 100 tokens always works
    function invariant_flashLoanAlwaysWorks() public {
        (bool ok,) = address(vault).call(abi.encodeCall(
            vault.flashLoan, (borrower, address(token), 100e18, "")));
        assertTrue(ok, "flash loan stopped working");
    }
}
