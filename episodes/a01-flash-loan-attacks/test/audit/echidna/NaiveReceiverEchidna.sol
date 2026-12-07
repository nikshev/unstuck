// SPDX-License-Identifier: MIT
pragma solidity =0.8.25;

import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156FlashBorrower.sol";
import {WETH} from "solmate/tokens/WETH.sol";
import {NaiveReceiverPool} from "../../../src/naive-receiver/NaiveReceiverPool.sol";
import {FlashLoanReceiver} from "../../../src/naive-receiver/FlashLoanReceiver.sol";
import {BasicForwarder} from "../../../src/naive-receiver/BasicForwarder.sol";
import {NaiveReceiverPoolFixed} from "../fix/NaiveReceiverPoolFixed.sol";
import {FlashLoanReceiverFixed} from "../fix/FlashLoanReceiverFixed.sol";

interface IHevmNR {
    function deal(address, uint256) external;
    function sign(uint256, bytes32) external returns (uint8, bytes32, bytes32);
    function addr(uint256) external returns (address);
}

interface INRPoolE {
    function flashLoan(IERC3156FlashBorrower, address, uint256, bytes calldata) external returns (bool);
    function withdraw(uint256, address payable) external;
    function deposit() external payable;
    function deposits(address) external view returns (uint256);
    function multicall(bytes[] calldata) external returns (bytes[] memory);
}

/// The honest deployer: deploys the pool with 1000 ETH (-> WETH deposit), is the fee receiver, owns the receiver.
contract NRDeployer {
    function deploy(BasicForwarder f, WETH w, bool fixed_) external payable returns (INRPoolE pool, address receiver) {
        pool = fixed_ ? INRPoolE(address(new NaiveReceiverPoolFixed{value: 1000e18}(address(f), payable(w), address(this))))
                      : INRPoolE(address(new NaiveReceiverPool{value: 1000e18}(address(f), payable(w), address(this))));
        receiver = fixed_ ? address(new FlashLoanReceiverFixed(address(pool))) : address(new FlashLoanReceiver(address(pool)));
        w.deposit{value: 10e18}(); w.transfer(receiver, 10e18);
    }
}

/// The fuzzed contract IS the attacker. Same actions as the Foundry handlers (NaiveNRHandler / StructuredNRHandler).
abstract contract NREchidnaBase is IERC3156FlashBorrower {
    IHevmNR constant hevm = IHevmNR(0x7109709ECfa91a80626fF3989D68f67F5b1DD12D);
    uint256 constant PLAYER_PK = 0xA11CE;
    WETH weth; BasicForwarder forwarder; INRPoolE pool; address receiver; NRDeployer deployer; address player;
    function _fixed() internal pure virtual returns (bool);

    constructor() {
        hevm.deal(address(this), 1020 ether);
        weth = new WETH(); forwarder = new BasicForwarder(); deployer = new NRDeployer();
        (pool, receiver) = deployer.deploy{value: 1010 ether}(forwarder, weth, _fixed());
        weth.deposit{value: 5 ether}();          // attacker: 5 WETH for fees + 5 ETH
        player = hevm.addr(PLAYER_PK);
    }

    // ---- naive actions
    function deposit(uint256 a) external { pool.deposit{value: a % (address(this).balance + 1)}(); }
    function withdraw(uint256 a, address to) external { pool.withdraw(a % (pool.deposits(address(this)) + 1), payable(to)); }
    function flashLoanOwn(uint256 a) external { pool.flashLoan(this, address(weth), a % (weth.balanceOf(address(pool)) + 1), ""); }
    function multicall(bytes[] calldata data) external { pool.multicall(data); }
    function forward(bytes calldata data) external { _forward(data); }

    function onFlashLoan(address, address token, uint256 amount, uint256 fee, bytes calldata) external returns (bytes32) {
        require(msg.sender == address(pool));
        WETH(payable(token)).approve(msg.sender, amount + fee);
        return keccak256("ERC3156FlashBorrower.onFlashLoan");
    }

    function _forward(bytes memory data) internal {
        BasicForwarder.Request memory req = BasicForwarder.Request({
            from: player, target: address(pool), value: 0, gas: 1_000_000,
            nonce: forwarder.nonces(player), data: data, deadline: block.timestamp + 1
        });
        bytes32 digest = keccak256(abi.encodePacked("\x19\x01", forwarder.domainSeparator(), forwarder.getDataHash(req)));
        (uint8 v, bytes32 r, bytes32 s) = hevm.sign(PLAYER_PK, digest);
        forwarder.execute(req, abi.encodePacked(r, s, v));
    }
    receive() external payable {}

    function echidna_receiverKeepsItsWeth() external view returns (bool) { return weth.balanceOf(receiver) >= 10e18; }
    function echidna_deployerKeepsDeposit() external view returns (bool) { return pool.deposits(address(deployer)) >= 1000e18; }
}

abstract contract NRStructuredActions is NREchidnaBase {
    function flashLoanFor(address r, uint256 a) external {
        pool.flashLoan(IERC3156FlashBorrower(r), address(weth), a % (weth.balanceOf(address(pool)) + 1), "");
    }
    function withdrawShaped(uint8 shape, uint256 a, address suffix) external {
        bytes memory call_ = abi.encodePacked(
            abi.encodeCall(INRPoolE.withdraw, (1 + a % weth.balanceOf(address(pool)), payable(address(this)))), suffix);
        bytes[] memory calls = new bytes[](1);
        calls[0] = call_;
        shape %= 4;
        if (shape == 0) { (bool ok,) = address(pool).call(call_); require(ok); }
        else if (shape == 1) _forward(call_);
        else if (shape == 2) pool.multicall(calls);
        else _forward(abi.encodeCall(INRPoolE.multicall, (calls)));
    }
}

contract NRNaiveE is NREchidnaBase { function _fixed() internal pure override returns (bool) { return false; } }
contract NRStructuredE is NRStructuredActions { function _fixed() internal pure override returns (bool) { return false; } }
contract NRFixedE is NRStructuredActions { function _fixed() internal pure override returns (bool) { return true; } }
