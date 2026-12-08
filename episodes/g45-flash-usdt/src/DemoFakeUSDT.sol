// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

/// @title  DemoFakeUSDT — EDUCATIONAL DEMO for the video "What is Flash USDT?" (g45)
/// @notice This is NOT USDT and it is worth nothing. It exists to show one fact:
///         a token's name and symbol are free text that whoever deploys it types in.
///         Real USDT is ONE specific contract address per chain — nothing else is USDT.
/// @dev    Testnet-bound on purpose: the constructor reverts on any chain except
///         Sepolia (11155111) and a local Anvil (31337). There is no price, no logo,
///         no "expiry" trick — only the minimum needed to show the balance in a wallet.
contract DemoFakeUSDT {
    string public constant name = "Tether USD (FAKE DEMO)";
    string public constant symbol = "USDT";
    uint8 public constant decimals = 6;

    address public immutable issuer;
    uint256 public totalSupply;
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    constructor() {
        require(block.chainid == 11155111 || block.chainid == 31337, "testnet demo only");
        issuer = msg.sender;
    }

    modifier onlyIssuer() {
        require(msg.sender == issuer, "only issuer");
        _;
    }

    /// Whoever deployed it prints any amount — no dollar ever goes in.
    function mint(address to, uint256 value) external onlyIssuer {
        totalSupply += value;
        balanceOf[to] += value;
        emit Transfer(address(0), to, value);
    }

    /// The "it expires in 90 days" story, demystified: the issuer simply takes it back.
    function vanish(address holder) external onlyIssuer {
        uint256 value = balanceOf[holder];
        balanceOf[holder] = 0;
        totalSupply -= value;
        emit Transfer(holder, address(0), value);
    }

    function transfer(address to, uint256 value) external returns (bool) {
        _move(msg.sender, to, value);
        return true;
    }

    function approve(address spender, uint256 value) external returns (bool) {
        allowance[msg.sender][spender] = value;
        emit Approval(msg.sender, spender, value);
        return true;
    }

    function transferFrom(address from, address to, uint256 value) external returns (bool) {
        allowance[from][msg.sender] -= value;
        _move(from, to, value);
        return true;
    }

    function _move(address from, address to, uint256 value) private {
        balanceOf[from] -= value;
        balanceOf[to] += value;
        emit Transfer(from, to, value);
    }
}
