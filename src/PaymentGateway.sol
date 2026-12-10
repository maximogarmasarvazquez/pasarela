// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Permit} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Permit.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

interface IReceiptNFT {
    function mintReceipt(address to) external returns (uint256 tokenId);
}

contract PaymentGateway is Ownable, Pausable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    uint16 public constant MAX_FEE_BPS = 1_000;

    IERC20 public immutable token;
    IReceiptNFT public immutable receipt;

    uint16 public feeBps;
    uint256 public accruedFees;

    mapping(address => uint256) public pending;
    mapping(bytes32 => bool) public paid;

    error ZeroAddress();
    error ZeroAmount();
    error FeeTooHigh(uint256 requested, uint256 max);
    error OrderAlreadyPaid(bytes32 orderRef);
    error NothingToWithdraw();

    event PaymentReceived(
        bytes32 indexed orderRef,
        address indexed payer,
        address indexed merchant,
        uint256 amount,
        uint256 fee,
        uint256 receiptId
    );

    event Withdrawn(address indexed merchant, uint256 amount);
    event FeesWithdrawn(address indexed to, uint256 amount);
    event FeeUpdated(uint16 oldFeeBps, uint16 newFeeBps);

    constructor(
        IERC20 token_,
        IReceiptNFT receipt_,
        address initialOwner,
        uint16 feeBps_
    ) Ownable(initialOwner) {
        if (
            address(token_) == address(0) ||
            address(receipt_) == address(0) ||
            initialOwner == address(0)
        ) revert ZeroAddress();

        if (feeBps_ > MAX_FEE_BPS) {
            revert FeeTooHigh(feeBps_, MAX_FEE_BPS);
        }

        token = token_;
        receipt = receipt_;
        feeBps = feeBps_;
    }

    function pay(
        address merchant,
        uint256 amount,
        bytes32 orderRef
    ) public whenNotPaused nonReentrant returns (uint256 receiptId) {
        return _pay(merchant, amount, orderRef);
    }

    function payWithPermit(
        address merchant,
        uint256 amount,
        bytes32 orderRef,
        uint256 deadline,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external whenNotPaused nonReentrant returns (uint256 receiptId) {
        try IERC20Permit(address(token)).permit(
            msg.sender,
            address(this),
            amount,
            deadline,
            v,
            r,
            s
        ) {} catch {}

        return _pay(merchant, amount, orderRef);
    }

    function _pay(
        address merchant,
        uint256 amount,
        bytes32 orderRef
    ) internal returns (uint256 receiptId) {
        if (merchant == address(0)) revert ZeroAddress();
        if (amount == 0) revert ZeroAmount();
        if (paid[orderRef]) revert OrderAlreadyPaid(orderRef);

        uint256 fee = Math.mulDiv(amount, feeBps, 10_000);

        // Effects
        paid[orderRef] = true;
        pending[merchant] += amount - fee;
        accruedFees += fee;

        // Interactions
        token.safeTransferFrom(msg.sender, address(this), amount);
        receiptId = receipt.mintReceipt(msg.sender);

        emit PaymentReceived(
            orderRef,
            msg.sender,
            merchant,
            amount,
            fee,
            receiptId
        );
    }

    function withdraw() external nonReentrant {
        uint256 amount = pending[msg.sender];

        if (amount == 0) revert NothingToWithdraw();

        // Effects
        pending[msg.sender] = 0;

        // Interaction
        token.safeTransfer(msg.sender, amount);

        emit Withdrawn(msg.sender, amount);
    }

    function withdrawFees(address to) external onlyOwner nonReentrant {
        if (to == address(0)) revert ZeroAddress();

        uint256 amount = accruedFees;
        accruedFees = 0;

        if (amount > 0) {
            token.safeTransfer(to, amount);
        }

        emit FeesWithdrawn(to, amount);
    }

    function setFeeBps(uint16 newFeeBps) external onlyOwner {
        if (newFeeBps > MAX_FEE_BPS) {
            revert FeeTooHigh(newFeeBps, MAX_FEE_BPS);
        }

        uint16 oldFeeBps = feeBps;
        feeBps = newFeeBps;

        emit FeeUpdated(oldFeeBps, newFeeBps);
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }
}
