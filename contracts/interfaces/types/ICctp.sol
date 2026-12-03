// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface ICctp {
    // tokenMessenger zero means no CCTP leg
    struct Cctp {
        address tokenMessenger;
        uint32 destinationDomain;
        bytes32 mintRecipient;
        bytes32 destinationCaller;
        bytes hookData;
        uint256 maxFee;
        uint32 minFinalityThreshold;
    }
}
