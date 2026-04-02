// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title Gate
 * @notice Transient execution gate for the Protocol.
 *
 *   Controls whether the singleton is open for state-changing operations.
 *   The Protocol opens the gate at the start of execute() and closes
 *   it after verifying all obligations are settled (OpenCount == 0).
 *
 *  SLOT
 *
 *   IS_OPEN uses a namespaced keccak256 slot — unique to this protocol,
 *   version-tagged, no collision with Solidity storage or other protocols.
 *
 *   The transient EVM context guarantees the slot resets to 0 at the end
 *   of every transaction — no explicit cleanup needed.
 *
 *  COST
 *
 *   open()  : 100 gas (TSTORE)
 *   close() : 100 gas (TSTORE)
 *   check() : 100 gas (TLOAD)
 *
 *   vs SSTORE-based reentrancy guard: ~22,900 gas per protected call.
 */
library Gate {
    bytes32 internal constant IS_OPEN = 0xd53c8417f2065a6064ed0bf84f708a45f7c60d93fe26e879c9bd072ceaaefb5a;

    error GateClosed();
    error GateAlreadyOpen();
    error ObligationsUnsettled();

    function open() internal {
        if (isOpen()) revert GateAlreadyOpen();
        assembly ("memory-safe") {
            tstore(IS_OPEN, 1)
        }
    }

    function close() internal {
        assembly ("memory-safe") {
            tstore(IS_OPEN, 0)
        }
    }

    function isOpen() internal view returns (bool result) {
        assembly ("memory-safe") {
            result := tload(IS_OPEN)
        }
    }

    /// @notice Revert if gate is closed. Called at the top of every Protocol operation.
    function requireOpen() internal view {
        if (!isOpen()) revert GateClosed();
    }
}
