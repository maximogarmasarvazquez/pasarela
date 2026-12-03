// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/VulnerableVault.sol";
import "../src/ReentrancyAttacker.sol";

contract VulnerableVaultTest is Test {
    VulnerableVault vault;
    ReentrancyAttacker attacker;

    address victim = makeAddr("victim");

    function setUp() public {
        vault = new VulnerableVault();
        attacker = new ReentrancyAttacker(payable(address(vault)));

        vm.deal(victim, 1 ether);

        vm.prank(victim);
        vault.deposit{value: 1 ether}();
    }

    function test_ReentrancyAttackIsBlocked() public {
        vm.expectRevert();

        attacker.attack{value: 1 ether}();

        // El ataque se revirtió y los fondos siguen protegidos.
        assertEq(address(vault).balance, 1 ether);
        assertEq(address(attacker).balance, 0);
        assertEq(vault.balances(victim), 1 ether);
        assertEq(vault.balances(address(attacker)), 0);
    }
}
