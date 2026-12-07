// SPDX-License-Identifier: MIT
// a01 fix of Damn Vulnerable DeFi v4 FlashLoanReceiver. One change, marked FIX: only loans the OWNER started.
pragma solidity =0.8.25;

import {IERC3156FlashBorrower} from "@openzeppelin/contracts/interfaces/IERC3156FlashBorrower.sol";
import {WETH} from "solmate/tokens/WETH.sol";

interface IPoolWeth { function weth() external view returns (WETH); }

contract FlashLoanReceiverFixed is IERC3156FlashBorrower {
    address private pool;
    address private immutable owner; // FIX

    error NotPool();
    error UnsupportedCurrency();
    error NotInitiatedByOwner();

    constructor(address _pool) {
        pool = _pool;
        owner = msg.sender; // FIX
    }

    function onFlashLoan(address initiator, address token, uint256 amount, uint256 fee, bytes calldata)
        external
        returns (bytes32)
    {
        if (msg.sender != pool) revert NotPool();
        if (initiator != owner) revert NotInitiatedByOwner(); // FIX: ERC-3156 says the receiver MUST check this
        if (token != address(IPoolWeth(pool).weth())) revert UnsupportedCurrency();

        WETH(payable(token)).approve(pool, amount + fee);
        return keccak256("ERC3156FlashBorrower.onFlashLoan");
    }
}
