// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";

/// @notice Deploy end-to-end para Base Sepolia (Lab 7):
///         1) PagoToken  2) PaymentReceipt  3) PaymentGateway
///         y configura permisos (gateway como minter del recibo).
contract Deploy is Script {
    uint256 internal constant INITIAL_SUPPLY = 1_000_000e6; // 1M tokens, 6 decimales
    uint16 internal constant FEE_BPS = 250; // 2.5%
    string internal constant RECEIPT_URI =
        "ipfs://bafkreihyeey4waxu7dzmhix2n5yzz2ivlc2nsjfw7xgg5fwx7onjodjq2e";

    function run()
        external
        returns (PagoToken token, PaymentReceipt receipt, PaymentGateway gateway)
    {
        address owner = vm.envAddress("OWNER_ADDRESS");

        vm.startBroadcast();

        // 1. ERC-20
        token = new PagoToken(owner, INITIAL_SUPPLY);

        // 2. NFT recibo
        receipt = new PaymentReceipt(owner);

        // 3. PaymentGateway
        gateway = new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(receipt)),
            owner,
            FEE_BPS
        );

        // Permisos: el gateway es el único que puede mintear recibos
        receipt.setMinter(address(gateway));
        receipt.setReceiptURI(RECEIPT_URI);

        vm.stopBroadcast();

        console.log("=== Deploy Lab 7 (Base Sepolia) ===");
        console.log("Owner:          ", owner);
        console.log("PagoToken:      ", address(token));
        console.log("PaymentReceipt: ", address(receipt));
        console.log("PaymentGateway: ", address(gateway));
        console.log("Fee (bps):      ", gateway.feeBps());
        console.log("Receipt minter: ", receipt.minter());
    }
}
