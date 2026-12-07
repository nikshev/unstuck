// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC3156FlashBorrower} from
    "@openzeppelin/contracts/interfaces/IERC3156FlashBorrower.sol";
import {WETH} from "solmate/tokens/WETH.sol";
import {NaiveReceiverPool} from
    "../../src/naive-receiver/NaiveReceiverPool.sol";
import {FlashLoanReceiver} from
    "../../src/naive-receiver/FlashLoanReceiver.sol";
import {BasicForwarder} from "../../src/naive-receiver/BasicForwarder.sol";
import {NaiveReceiverPoolFixed} from "./fix/NaiveReceiverPoolFixed.sol";
import {FlashLoanReceiverFixed} from "./fix/FlashLoanReceiverFixed.sol";

// what both pools (the original and our fix) expose
interface INRPool {
    function flashLoan(IERC3156FlashBorrower, address, uint256,
                       bytes calldata) external returns (bool);
    function withdraw(uint256, address payable) external;
    function deposit() external payable;
    function deposits(address) external view returns (uint256);
    function multicall(bytes[] calldata) external returns (bytes[] memory);
}

// naive: the attacker (5 WETH + 5 ether) can call every pool function,
// borrow for ITSELF, and relay the player's signed requests with ANY bytes
contract NaiveNRHandler is Test, IERC3156FlashBorrower {
    INRPool pool; WETH weth; BasicForwarder forwarder;
    uint256 constant PLAYER_PK = 0xA11CE;
    address player = vm.addr(PLAYER_PK);
    constructor(INRPool p, WETH w, BasicForwarder f) payable {
        pool = p; weth = w; forwarder = f;
    }

    function deposit(uint256 a) external {
        pool.deposit{value: bound(a, 0, address(this).balance)}();
    }
    function withdraw(uint256 a, address to) external {
        pool.withdraw(bound(a, 0, pool.deposits(address(this))),
                      payable(to));
    }
    function flashLoanOwn(uint256 a) external {
        pool.flashLoan(this, address(weth),
                       bound(a, 0, weth.balanceOf(address(pool))), "");
    }
    function multicall(bytes[] calldata data) external {
        pool.multicall(data);
    }
    function forward(bytes calldata data) external { _forward(data); }

    function onFlashLoan(address, address token, uint256 amount,
                         uint256 fee, bytes calldata)
        external returns (bytes32)
    {
        require(msg.sender == address(pool));
        WETH(payable(token)).approve(msg.sender, amount + fee);
        return keccak256("ERC3156FlashBorrower.onFlashLoan");
    }

    // a meta-transaction: the player signs it, anyone may relay it
    function _forward(bytes memory data) internal {
        BasicForwarder.Request memory req = BasicForwarder.Request({
            from: player, target: address(pool), value: 0,
            gas: 1_000_000, nonce: forwarder.nonces(player),
            data: data, deadline: block.timestamp + 1
        });
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01",
            forwarder.domainSeparator(), forwarder.getDataHash(req)));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(PLAYER_PK, digest);
        forwarder.execute(req, abi.encodePacked(r, s, v));
    }
    receive() external payable {}
}
// structured: the fuzzer ALSO picks (a) WHO a loan is for, and
// (b) the SHAPE of a withdraw, with an address glued to its end
contract StructuredNRHandler is NaiveNRHandler {
    constructor(INRPool p, WETH w, BasicForwarder f)
        payable NaiveNRHandler(p, w, f) {}

    function flashLoanFor(address receiver, uint256 a) external {
        pool.flashLoan(IERC3156FlashBorrower(receiver), address(weth),
                       bound(a, 0, weth.balanceOf(address(pool))), "");
    }
    function withdrawShaped(uint8 shape, uint256 a, address suffix)
        external
    {
        bytes memory call_ = abi.encodePacked(
            abi.encodeCall(INRPool.withdraw,
                (bound(a, 1, weth.balanceOf(address(pool))),
                 payable(address(this)))),
            suffix);
        bytes[] memory calls = new bytes[](1);
        calls[0] = call_;
        shape %= 4;
        if (shape == 0) {                                  // 0: direct
            (bool ok,) = address(pool).call(call_);
            require(ok);
        }
        else if (shape == 1) _forward(call_);         // 1: forwarder only
        else if (shape == 2) pool.multicall(calls);   // 2: multicall only
        // 3: forwarder + multicall
        else _forward(abi.encodeCall(INRPool.multicall, (calls)));
    }
}
abstract contract NRBase is Test {
    WETH weth; BasicForwarder forwarder; INRPool pool; address receiver;
    // the deployer made the pool (1000 WETH deposit) and gets the fees
    address deployer = address(this);
    function _deploy() internal virtual;
    function _handler() internal virtual returns (address);

    function setUp() public {
        weth = new WETH();
        forwarder = new BasicForwarder();
        _deploy();                  // pool: 1000 WETH, receiver: 10 WETH
        address h = _handler();
        vm.deal(h, 10 ether);
        vm.prank(h); weth.deposit{value: 5 ether}();   // 5 WETH + 5 ether
        targetContract(h);
    }

    // promise R: the receiver never starts a loan, so it keeps its WETH
    function invariant_receiverKeepsItsWeth() public view {
        assertGe(weth.balanceOf(receiver), 10e18, "receiver lost WETH");
    }
    // promise D: the deployer never withdraws; its deposit cannot shrink
    function invariant_deployerKeepsDeposit() public view {
        assertGe(pool.deposits(deployer), 1000e18,
                 "deployer's deposit shrank");
    }
}

abstract contract NROriginal is NRBase {
    function _deploy() internal override {
        pool = INRPool(address(new NaiveReceiverPool{value: 1000e18}(
            address(forwarder), payable(weth), deployer)));
        receiver = address(new FlashLoanReceiver(address(pool)));
        weth.deposit{value: 10e18}(); weth.transfer(receiver, 10e18);
    }
}

contract NRNaive is NROriginal {
    function _handler() internal override returns (address) {
        return address(new NaiveNRHandler(pool, weth, forwarder));
    }
}

contract NRStructured is NROriginal {
    function _handler() internal override returns (address) {
        return address(new StructuredNRHandler(pool, weth, forwarder));
    }
}

contract NRFixedStructured is NRBase {
    function _deploy() internal override {
        pool = INRPool(address(new NaiveReceiverPoolFixed{value: 1000e18}(
            address(forwarder), payable(weth), deployer)));
        receiver = address(new FlashLoanReceiverFixed(address(pool)));
        weth.deposit{value: 10e18}(); weth.transfer(receiver, 10e18);
    }
    function _handler() internal override returns (address) {
        return address(new StructuredNRHandler(pool, weth, forwarder));
    }
}
