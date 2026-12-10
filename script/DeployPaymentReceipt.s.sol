// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract DeployPaymentReceipt is Script {
    function run() external returns (PaymentReceipt receipt) {
        address deployer = vm.envAddress("OWNER_ADDRESS");

        vm.startBroadcast();

        receipt = new PaymentReceipt(deployer);

        vm.stopBroadcast();

        console.log("PaymentReceipt desplegado en:", address(receipt));
        console.log("Owner:", receipt.owner());
        console.log("Minter:", receipt.minter());
    }
}
