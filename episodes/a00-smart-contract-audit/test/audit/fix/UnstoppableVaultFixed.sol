// SPDX-License-Identifier: MIT
// Fixed copy of Damn Vulnerable DeFi v4 UnstoppableVault (MIT). Three changes, each marked FIX.
pragma solidity =0.8.25;

import {ReentrancyGuard} from "solady/utils/ReentrancyGuard.sol";
import {FixedPointMathLib} from "solmate/utils/FixedPointMathLib.sol";
import {Owned} from "solmate/auth/Owned.sol";
import {SafeTransferLib, ERC4626, ERC20} from "solmate/tokens/ERC4626.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {IERC3156FlashBorrower, IERC3156FlashLender} from "@openzeppelin/contracts/interfaces/IERC3156.sol";

contract UnstoppableVaultFixed is IERC3156FlashLender, ReentrancyGuard, Owned, ERC4626, Pausable {
    using SafeTransferLib for ERC20;
    using FixedPointMathLib for uint256;

    uint256 public constant FEE_FACTOR = 0.05 ether;
    uint64 public constant GRACE_PERIOD = 30 days;
    uint64 public immutable end = uint64(block.timestamp) + GRACE_PERIOD;
    address public feeRecipient;

    error InvalidAmount(uint256 amount);
    error RepayFailed();
    error CallbackFailed();
    error UnsupportedCurrency();

    constructor(ERC20 _token, address _owner, address _feeRecipient)
        ERC4626(_token, "Too Damn Valuable Token", "tDVT")
        Owned(_owner)
    {
        feeRecipient = _feeRecipient;
    }

    function maxFlashLoan(address _token) public view nonReadReentrant returns (uint256) {
        if (address(asset) != _token) return 0;
        return totalAssets();
    }

    function flashFee(address _token, uint256 _amount) public view returns (uint256) {
        if (address(asset) != _token) revert UnsupportedCurrency();
        return _fee(_amount, maxFlashLoan(_token));
    }

    // FIX 3: the fee is decided from the balance BEFORE the tokens leave (the original asked after,
    // so any loan above half the vault paid 5%).
    function _fee(uint256 amount, uint256 available) internal view returns (uint256) {
        if (block.timestamp < end && amount < available) return 0;
        return amount.mulWadUp(FEE_FACTOR);
    }

    function totalAssets() public view override nonReadReentrant returns (uint256) {
        return asset.balanceOf(address(this));
    }

    // FIX 2: nonReentrant. deposit/withdraw/redeem cannot run inside the callback any more,
    // so nobody can buy shares while the vault is half empty.
    function flashLoan(IERC3156FlashBorrower receiver, address _token, uint256 amount, bytes calldata data)
        external
        nonReentrant
        returns (bool)
    {
        if (amount == 0) revert InvalidAmount(0);
        if (address(asset) != _token) revert UnsupportedCurrency();
        uint256 balanceBefore = asset.balanceOf(address(this)); // the view is read-guarded, we hold the lock
        uint256 fee = _fee(amount, balanceBefore);

        // FIX 1: no `convertToShares(totalSupply) != balanceBefore` check. A donation does not break
        // anything; what matters is that the loan came back, checked after the callback.
        ERC20(_token).safeTransfer(address(receiver), amount);
        if (
            receiver.onFlashLoan(msg.sender, address(asset), amount, fee, data)
                != keccak256("IERC3156FlashBorrower.onFlashLoan")
        ) revert CallbackFailed();
        ERC20(_token).safeTransferFrom(address(receiver), address(this), amount + fee);
        if (asset.balanceOf(address(this)) < balanceBefore + fee) revert RepayFailed();
        ERC20(_token).safeTransfer(feeRecipient, fee);
        return true;
    }

    function beforeWithdraw(uint256, uint256) internal override nonReentrant {}
    function afterDeposit(uint256, uint256) internal override nonReentrant whenNotPaused {}

    function setFeeRecipient(address _feeRecipient) external onlyOwner {
        if (_feeRecipient != address(this)) feeRecipient = _feeRecipient;
    }

    function execute(address target, bytes memory data) external onlyOwner whenPaused {
        (bool success,) = target.delegatecall(data);
        require(success);
    }

    function setPause(bool flag) external onlyOwner {
        if (flag) _pause();
        else _unpause();
    }
}
