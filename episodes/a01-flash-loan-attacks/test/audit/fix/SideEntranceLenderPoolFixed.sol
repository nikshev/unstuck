// SPDX-License-Identifier: MIT
// a01 fix of Damn Vulnerable DeFi v4 SideEntranceLenderPool. Two changes, marked FIX.
pragma solidity =0.8.25;

import {SafeTransferLib} from "solady/utils/SafeTransferLib.sol";

interface IFlashLoanEtherReceiver {
    function execute() external payable;
}

contract SideEntranceLenderPoolFixed {
    mapping(address => uint256) public balances;
    bool private inLoan; // FIX 1: while a loan is open, a deposit cannot be used as the repayment

    error RepayFailed();
    error LoanInProgress();

    event Deposit(address indexed who, uint256 amount);
    event Withdraw(address indexed who, uint256 amount);

    function deposit() external payable {
        if (inLoan) revert LoanInProgress(); // FIX 1
        unchecked {
            balances[msg.sender] += msg.value;
        }
        emit Deposit(msg.sender, msg.value);
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];

        delete balances[msg.sender];
        emit Withdraw(msg.sender, amount);

        SafeTransferLib.safeTransferETH(msg.sender, amount);
    }

    function flashLoan(uint256 amount) external {
        if (inLoan) revert LoanInProgress(); // FIX 1 (no nested loans either)
        inLoan = true;
        uint256 balanceBefore = address(this).balance;

        IFlashLoanEtherReceiver(msg.sender).execute{value: amount}();

        if (address(this).balance < balanceBefore) {
            revert RepayFailed();
        }
        inLoan = false;
    }

    // FIX 2: a repayment path that is NOT a deposit. Without it, deposit() was the ONLY way to send ETH back.
    receive() external payable {}
}
