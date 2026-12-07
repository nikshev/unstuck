// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {DamnValuableToken} from "../../src/DamnValuableToken.sol";
import {TrusterLenderPool} from "../../src/truster/TrusterLenderPool.sol";

// naive: the attacker passes ANY target and ANY bytes
contract NaiveHandler is Test {
    DamnValuableToken token;
    TrusterLenderPool pool;
    address player;
    constructor(DamnValuableToken t, TrusterLenderPool p, address pl) {
        token = t; pool = p; player = pl;
    }
    function flashLoan(uint256 amount, address target, bytes calldata data)
        external
    {
        amount = bound(amount, 0, token.balanceOf(address(pool)));
        vm.prank(player);
        pool.flashLoan(amount, address(pool), target, data);  // pool repays
    }
    function pull(uint256 a) external {
        vm.prank(player);
        token.transferFrom(address(pool), player, bound(a, 1, 1_000_000e18));
    }
}
// structured: the fuzzer picks WHICH token function the pool will call
contract StructuredHandler is Test {
    DamnValuableToken token;
    TrusterLenderPool pool;
    address player;
    constructor(DamnValuableToken t, TrusterLenderPool p, address pl) {
        token = t; pool = p; player = pl;
    }
    function flashLoanCallingToken(uint256 amount, uint8 fn, address who,
                                   uint256 value) external {
        amount = bound(amount, 0, token.balanceOf(address(pool)));
        bytes memory data =
            fn % 3 == 0 ? abi.encodeCall(token.approve, (who, value))
          : fn % 3 == 1 ? abi.encodeCall(token.transfer, (who, 0))
          :               abi.encodeCall(token.balanceOf, (who));
        vm.prank(player);
        pool.flashLoan(amount, address(pool), address(token), data);
    }
    function pull(uint256 a) external {
        vm.prank(player);
        token.transferFrom(address(pool), player, bound(a, 1, 1_000_000e18));
    }
}
abstract contract Base is Test {
    DamnValuableToken token;
    TrusterLenderPool pool;
    address player = makeAddr("player");

    function deploy() internal {
        token = new DamnValuableToken();
        pool = new TrusterLenderPool(token);
        token.transfer(address(pool), 1_000_000e18);
    }

    // the promise: the pool's tokens never leave it for good
    function invariant_poolKeepsItsTokens() public view {
        assertEq(token.balanceOf(address(pool)), 1_000_000e18,
                 "pool lost tokens");
    }
}

contract TrusterNaive is Base {
    function setUp() public {
        deploy();
        targetContract(address(new NaiveHandler(token, pool, player)));
    }
}

contract TrusterStructured is Base {
    function setUp() public {
        deploy();
        targetContract(address(new StructuredHandler(token, pool, player)));
    }
}
