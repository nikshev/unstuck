// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test, stdError} from "forge-std/Test.sol";
import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156FlashBorrower.sol";
import {WETH} from "solmate/tokens/WETH.sol";
import {NaiveReceiverPool} from "../../src/naive-receiver/NaiveReceiverPool.sol";
import {BasicForwarder} from "../../src/naive-receiver/BasicForwarder.sol";

contract PayingBorrower is IERC3156FlashBorrower {
    function onFlashLoan(address, address token, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        WETH(payable(token)).approve(msg.sender, amount + fee);
        return keccak256("ERC3156FlashBorrower.onFlashLoan");
    }
}

/// Claude's secondary findings on Naive Receiver, checked by tests (original code).
contract NaiveReceiverClaudeFindings is Test {
    WETH weth; BasicForwarder forwarder; NaiveReceiverPool pool; PayingBorrower borrower;
    uint256 constant PK = 0xA11CE;
    address player = vm.addr(PK);

    function setUp() public {
        weth = new WETH(); forwarder = new BasicForwarder();
        pool = new NaiveReceiverPool{value: 1000e18}(address(forwarder), payable(weth), address(this));
        borrower = new PayingBorrower();
        weth.deposit{value: 10e18}(); weth.transfer(address(borrower), 5e18);
    }

    /// Finding: "maxFlashLoan can report more than flashLoan will lend" — after a 1 WETH donation.
    function test_donationMakesMaxFlashLoanRevert() public {
        weth.transfer(address(pool), 1e18);                         // donation, not a deposit
        uint256 max = pool.maxFlashLoan(address(weth));
        assertEq(max, 1001e18);
        assertEq(pool.totalDeposits(), 1000e18);
        vm.expectRevert(stdError.arithmeticError);                 // totalDeposits -= amount underflows
        pool.flashLoan(borrower, address(weth), max, "");
        pool.flashLoan(borrower, address(weth), 1000e18, "");      // up to totalDeposits still works
    }

    /// Finding: "forwarder burns the nonce and keeps the ETH when the inner call fails".
    function test_forwarderSilentFailureKeepsEthAndBurnsNonce() public {
        BasicForwarder.Request memory req = BasicForwarder.Request({
            from: player, target: address(pool), value: 1 ether, gas: 1_000_000, nonce: 0,
            data: abi.encodeCall(pool.withdraw, (1, payable(player))), deadline: block.timestamp + 1   // non-payable + no deposit -> fails
        });
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", forwarder.domainSeparator(), forwarder.getDataHash(req)));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PK, digest);
        vm.deal(player, 1 ether);
        vm.prank(player);
        bool ok = forwarder.execute{value: 1 ether}(req, abi.encodePacked(r, s, v));
        assertFalse(ok);                                            // no revert, just false
        assertEq(forwarder.nonces(player), 1);                      // nonce consumed
        assertEq(address(forwarder).balance, 1 ether);             // 1 ETH stuck: the forwarder has no way to send it out
    }
}
