// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Errors} from "@openzeppelin/contracts/interfaces/draft-IERC6093.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Pausable} from "@openzeppelin/contracts/utils/Pausable.sol";

import {PagoToken} from "../src/PagoToken.sol";
import {PaymentReceipt} from "../src/PaymentReceipt.sol";
import {PaymentGateway, IReceiptNFT} from "../src/PaymentGateway.sol";

contract PaymentGatewayTest is Test {
    PagoToken token;
    PaymentReceipt nft;
    PaymentGateway gw;

    address owner = makeAddr("owner");
    address merchant = makeAddr("merchant");
    address alice = makeAddr("alice");

    uint256 constant INITIAL_SUPPLY = 1_000_000e6;
    uint256 constant AMOUNT = 100e6;

    event PaymentReceived(
        bytes32 indexed orderRef,
        address indexed payer,
        address indexed merchant,
        uint256 amount,
        uint256 fee,
        uint256 receiptId
    );

    function setUp() public {
        token = new PagoToken(owner, INITIAL_SUPPLY);
        nft = new PaymentReceipt(owner);

        gw = new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(nft)),
            owner,
            250
        );

        vm.prank(owner);
        nft.setMinter(address(gw));

        deal(address(token), alice, 1_000e6);
    }

    function test_pay_creditsMerchantAndMintsReceipt() public {
        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);
        uint256 id = gw.pay(merchant, AMOUNT, keccak256("order-1"));
        vm.stopPrank();

        assertEq(nft.ownerOf(id), alice);
        assertEq(gw.pending(merchant), 97.5e6);
        assertEq(gw.accruedFees(), 2.5e6);
        assertEq(token.balanceOf(address(gw)), AMOUNT);
    }

    function test_pay_emitsPaymentReceived() public {
        bytes32 orderRef = keccak256("order-event");
        uint256 fee = AMOUNT * 250 / 10_000;
        uint256 netAmount = AMOUNT - fee;

        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);
        vm.expectEmit(true, true, true, true, address(gw));
        emit PaymentReceived(
            orderRef,
            alice,
            merchant,
            AMOUNT,
            fee,
            0
        );

        gw.pay(merchant, AMOUNT, orderRef);
        vm.stopPrank();

        assertEq(gw.pending(merchant), netAmount);
    }

    function test_RevertWhen_InsufficientAllowance() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                IERC20Errors.ERC20InsufficientAllowance.selector,
                address(gw),
                0,
                AMOUNT
            )
        );

        vm.prank(alice);
        gw.pay(merchant, AMOUNT, keccak256("no-allowance"));
    }

    function test_RevertWhen_OrderAlreadyPaid() public {
        bytes32 orderRef = keccak256("duplicate");

        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT * 2);
        gw.pay(merchant, AMOUNT, orderRef);

        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentGateway.OrderAlreadyPaid.selector,
                orderRef
            )
        );
        gw.pay(merchant, AMOUNT, orderRef);
        vm.stopPrank();
    }

    function test_RevertWhen_ZeroAmount() public {
        vm.prank(alice);
        vm.expectRevert(PaymentGateway.ZeroAmount.selector);
        gw.pay(merchant, 0, keccak256("zero"));
    }

    function test_withdraw_transfersMerchantBalance() public {
        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);
        gw.pay(merchant, AMOUNT, keccak256("withdraw"));
        vm.stopPrank();

        uint256 expected = 97.5e6;

        vm.prank(merchant);
        gw.withdraw();

        assertEq(token.balanceOf(merchant), expected);
        assertEq(gw.pending(merchant), 0);

        vm.prank(merchant);
        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        gw.withdraw();
    }

    function test_pay_revertsWhenPaused() public {
        vm.prank(owner);
        gw.pause();

        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);

        vm.expectRevert(Pausable.EnforcedPause.selector);
        gw.pay(merchant, AMOUNT, keccak256("paused"));
        vm.stopPrank();
    }

    function test_setFeeBps_revertsForNonOwner() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                Ownable.OwnableUnauthorizedAccount.selector,
                alice
            )
        );

        vm.prank(alice);
        gw.setFeeBps(300);
    }

    function test_setFeeBps_revertsAboveMaximum() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentGateway.FeeTooHigh.selector,
                1_001,
                1_000
            )
        );

        vm.prank(owner);
        gw.setFeeBps(1_001);
    }

    function test_withdrawFees_transfersAccruedFees() public {
        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);
        gw.pay(merchant, AMOUNT, keccak256("fees"));
        vm.stopPrank();

        vm.prank(owner);
        gw.withdrawFees(owner);

        assertEq(token.balanceOf(owner), INITIAL_SUPPLY + 2.5e6);
        assertEq(gw.accruedFees(), 0);
    }

    function test_payWithPermit_validSignature() public {
        (address signer, uint256 privateKey) = makeAddrAndKey("permit-signer");
        deal(address(token), signer, AMOUNT);

        uint256 deadline = block.timestamp + 1 days;
        uint256 nonce = token.nonces(signer);

        bytes32 structHash = keccak256(
            abi.encode(
                keccak256(
                    "Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"
                ),
                signer,
                address(gw),
                AMOUNT,
                nonce,
                deadline
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, digest);

        vm.prank(signer);
        uint256 id = gw.payWithPermit(
            merchant,
            AMOUNT,
            keccak256("permit-valid"),
            deadline,
            v,
            r,
            s
        );

        assertEq(nft.ownerOf(id), signer);
        assertEq(gw.pending(merchant), 97.5e6);
        assertEq(token.allowance(signer, address(gw)), 0);
    }

    function test_payWithPermit_expiredSignatureAndNoAllowance() public {
        (address signer, uint256 privateKey) = makeAddrAndKey("expired-signer");
        deal(address(token), signer, AMOUNT);

        uint256 deadline = block.timestamp + 1 days;

        bytes32 structHash = keccak256(
            abi.encode(
                keccak256(
                    "Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)"
                ),
                signer,
                address(gw),
                AMOUNT,
                token.nonces(signer),
                deadline
            )
        );

        bytes32 digest = keccak256(
            abi.encodePacked(
                "\x19\x01",
                token.DOMAIN_SEPARATOR(),
                structHash
            )
        );

        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, digest);

        vm.warp(deadline + 1);

        vm.expectRevert(
            abi.encodeWithSelector(
                IERC20Errors.ERC20InsufficientAllowance.selector,
                address(gw),
                0,
                AMOUNT
            )
        );

        vm.prank(signer);
        gw.payWithPermit(
            merchant,
            AMOUNT,
            keccak256("permit-expired"),
            deadline,
            v,
            r,
            s
        );
    }

    function testFuzz_pay_splitsAmountExactly(
        uint256 amount,
        uint16 feeBps
    ) public {
        amount = bound(amount, 1, 1_000_000e6);
        feeBps = uint16(bound(feeBps, 0, gw.MAX_FEE_BPS()));

        vm.prank(owner);
        gw.setFeeBps(feeBps);

        deal(address(token), alice, amount);

        vm.startPrank(alice);
        token.approve(address(gw), amount);
        gw.pay(merchant, amount, keccak256(abi.encode(amount, feeBps)));
        vm.stopPrank();

        uint256 expectedFee = (amount * feeBps) / 10_000;
        uint256 expectedNet = amount - expectedFee;

        assertEq(gw.pending(merchant), expectedNet);
        assertEq(gw.accruedFees(), expectedFee);
        assertEq(token.balanceOf(address(gw)), amount);
        assertEq(
            gw.pending(merchant) + gw.accruedFees(),
            amount
        );
    }

    function testFuzz_withdraw_onlyOwnBalance(address stranger) public {
        vm.assume(stranger != merchant);

        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);
        gw.pay(merchant, AMOUNT, keccak256("fuzz-withdraw"));
        vm.stopPrank();

        vm.expectRevert(PaymentGateway.NothingToWithdraw.selector);
        vm.prank(stranger);
        gw.withdraw();

        assertEq(gw.pending(merchant), 97.5e6);
    }

    // --- Tests adicionales para mejorar la cobertura ---

    function test_constructorRevertsWithZeroToken() public {
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);

        new PaymentGateway(
            IERC20(address(0)),
            IReceiptNFT(address(nft)),
            owner,
            250
        );
    }

    function test_constructorRevertsWithZeroReceipt() public {
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);

        new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(0)),
            owner,
            250
        );
    }

    function test_constructorRevertsWithFeeAboveMaximum() public {
        vm.expectRevert(
            abi.encodeWithSelector(
                PaymentGateway.FeeTooHigh.selector,
                uint16(1001),
                uint16(1000)
            )
        );

        new PaymentGateway(
            IERC20(address(token)),
            IReceiptNFT(address(nft)),
            owner,
            1001
        );
    }

    function test_payRevertsWithZeroMerchant() public {
        vm.startPrank(alice);
        token.approve(address(gw), AMOUNT);

        vm.expectRevert(PaymentGateway.ZeroAddress.selector);
        gw.pay(address(0), AMOUNT, keccak256("zero-merchant"));

        vm.stopPrank();
    }

    function test_withdrawFeesRevertsWithZeroAddress() public {
        vm.expectRevert(PaymentGateway.ZeroAddress.selector);

        vm.prank(owner);
        gw.withdrawFees(address(0));
    }

    function test_unpause() public {
        vm.startPrank(owner);

        gw.pause();
        assertTrue(gw.paused());

        gw.unpause();
        assertFalse(gw.paused());

        vm.stopPrank();
    }
}
