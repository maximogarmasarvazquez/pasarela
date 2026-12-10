
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {GatewayHandler} from "./handlers/GatewayHandler.sol";

contract PaymentGatewayInvariantTest is Test {
    PagoToken token;
    PaymentReceipt nft;
    PaymentGateway gw;
    GatewayHandler handler;

    function setUp() public {
        address owner = address(this);

        token = new PagoToken(owner, 1_000_000e6);
        nft = new PaymentReceipt(owner);

        gw = new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(nft)),
            owner,
            250
        );

        nft.setMinter(address(gw));

        handler = new GatewayHandler(token, gw, owner);

        targetContract(address(handler));
    }

    // Todo lo cobrado menos lo retirado debe quedar en el gateway.
    function invariant_balanceMatchesAccounting() public view {
        assertEq(
            token.balanceOf(address(gw)),
            handler.totalPaid() - handler.totalWithdrawn()
        );
    }

    // El saldo del gateway debe coincidir con las deudas y comisiones.
    function invariant_solvent() public view {
        uint256 accounted = gw.accruedFees();

        for (uint256 i; i < handler.merchantsLength(); ++i) {
            accounted += gw.pending(handler.merchants(i));
        }

        assertEq(token.balanceOf(address(gw)), accounted);
    }
}

