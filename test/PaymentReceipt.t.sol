// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";

contract PaymentReceiptTest is Test {
    PaymentReceipt receipt;

    address owner = makeAddr("owner");
    address alice = makeAddr("alice");
    address gateway = makeAddr("gateway");

    string constant URI = "ipfs://bafyExampleCid/receipt-0.json";

    function setUp() public {
        receipt = new PaymentReceipt(owner);

        vm.startPrank(owner);
        receipt.setMinter(gateway);
        receipt.setReceiptURI(URI);
        vm.stopPrank();
    }

    function test_GatewayMintsReceipt() public {
        vm.prank(gateway);
        uint256 id = receipt.mintReceipt(alice);

        assertEq(id, 0);
        assertEq(receipt.ownerOf(0), alice);
        assertEq(receipt.tokenURI(0), URI);
    }

    function test_RevertWhen_NonMinterMints() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentReceipt.NotMinter.selector,
                alice
            )
        );

        vm.prank(alice);
        receipt.mintReceipt(alice);
    }

    function test_RevertWhen_NonOwnerSetsMinter() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                Ownable.OwnableUnauthorizedAccount.selector,
                alice
            )
        );

        vm.prank(alice);
        receipt.setMinter(alice);
    }

    function testFuzz_IdsAreSequential(uint8 n) public {
        vm.startPrank(gateway);

        for (uint256 i = 0; i < n; i++) {
            assertEq(receipt.mintReceipt(alice), i);
        }

        vm.stopPrank();

        assertEq(receipt.balanceOf(alice), n);
    }
}
