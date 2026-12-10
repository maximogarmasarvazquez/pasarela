// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract DeployGateway is Script {
    function run() external returns (PaymentGateway gateway) {
        address owner = vm.envAddress("OWNER_ADDRESS");
        address tokenAddress = vm.envAddress("TOKEN_ADDRESS");
        address receiptAddress = vm.envAddress("RECEIPT_ADDRESS");

        vm.startBroadcast();

        gateway = new PaymentGateway(
            IERC20(tokenAddress),
            IReceiptNFT(receiptAddress),
            owner,
            250
        );

        PaymentReceipt nft = PaymentReceipt(receiptAddress);
        nft.setMinter(address(gateway));
        nft.setReceiptURI(
            "ipfs://bafkreihyeey4waxu7dzmhix2n5yzz2ivlc2nsjfw7xgg5fwx7onjodjq2e"
        );

        vm.stopBroadcast();

        console.log("PaymentGateway desplegado en:", address(gateway));
        console.log("Owner:", gateway.owner());
        console.log("Token:", address(gateway.token()));
        console.log("Receipt:", address(gateway.receipt()));
        console.log("Fee BPS:", gateway.feeBps());
        console.log("NFT Minter:", nft.minter());
    }
}
