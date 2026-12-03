// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract TokenMessengerV2_Mock {
    bool public fail;
    uint256 public amount;
    uint32 public domain;
    bytes32 public recipient;
    bytes32 public caller;
    uint32 public finality;
    bytes public hookData;

    function setFail(bool fail_) external {
        fail = fail_;
    }

    function depositForBurn(
        uint256 amount_,
        uint32 domain_,
        bytes32 recipient_,
        address token,
        bytes32 caller_,
        uint256,
        uint32 finality_
    ) public {
        require(!fail, "burn failed");
        IERC20(token).transferFrom(msg.sender, address(this), amount_);

        amount = amount_;
        domain = domain_;
        recipient = recipient_;
        caller = caller_;
        finality = finality_;
    }

    function depositForBurnWithHook(
        uint256 amount_,
        uint32 domain_,
        bytes32 recipient_,
        address token,
        bytes32 caller_,
        uint256 maxFee,
        uint32 finality_,
        bytes calldata hookData_
    ) external {
        depositForBurn(
            amount_,
            domain_,
            recipient_,
            token,
            caller_,
            maxFee,
            finality_
        );
        hookData = hookData_;
    }
}
