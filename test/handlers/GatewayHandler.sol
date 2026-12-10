
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {PagoToken} from "../../src/PagoToken.sol";
import {PaymentGateway} from "../../src/PaymentGateway.sol";

contract GatewayHandler is Test {
    PagoToken public immutable token;
    PaymentGateway public immutable gw;
    address public immutable owner;

    address[] public payers;
    address[] public merchants;

    uint256 public totalPaid;
    uint256 public totalWithdrawn;
    uint256 private nonce;

    constructor(
        PagoToken token_,
        PaymentGateway gw_,
        address owner_
    ) {
        token = token_;
        gw = gw_;
        owner = owner_;

        payers.push(makeAddr("payer1"));
        payers.push(makeAddr("payer2"));
        payers.push(makeAddr("payer3"));

        merchants.push(makeAddr("merchant1"));
        merchants.push(makeAddr("merchant2"));
        merchants.push(makeAddr("merchant3"));
    }

    function pay(
        uint256 payerSeed,
        uint256 merchantSeed,
        uint256 amount
    ) external {
        address payer = payers[payerSeed % payers.length];
        address merchant = merchants[merchantSeed % merchants.length];

        amount = bound(amount, 1, 1_000_000e6);

        deal(
            address(token),
            payer,
            token.balanceOf(payer) + amount
        );

        vm.startPrank(payer);
        token.approve(address(gw), amount);
        gw.pay(
            merchant,
            amount,
            keccak256(abi.encode(++nonce))
        );
        vm.stopPrank();

        totalPaid += amount;
    }

    function withdraw(uint256 merchantSeed) external {
        address merchant = merchants[merchantSeed % merchants.length];
        uint256 amount = gw.pending(merchant);

        if (amount == 0) return;

        vm.prank(merchant);
        gw.withdraw();

        totalWithdrawn += amount;
    }

    function withdrawFees() external {
        uint256 amount = gw.accruedFees();

        if (amount == 0) return;

        vm.prank(owner);
        gw.withdrawFees(owner);

        totalWithdrawn += amount;
    }

    function payersLength() external view returns (uint256) {
        return payers.length;
    }

    function merchantsLength() external view returns (uint256) {
        return merchants.length;
    }
}

