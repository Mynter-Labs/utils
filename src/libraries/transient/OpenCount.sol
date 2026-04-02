// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title OpenCount
 * @notice Transient counter of unsettled obligations within an execute() call.
 *
 *   Incremented when a Ledger entry transitions 0 → nonzero.
 *   Decremented when a Ledger entry transitions nonzero → 0.
 *   Gate.close() in Protocol.execute() requires this to equal 0.
 *
 *   This guarantees: every debit has a matching settle(),
 *                    every credit has a matching take().
 *
 *  SLOT
 *
 *   Namespaced keccak256 — unique to this protocol, version-tagged.
 */
library OpenCount {
    bytes32 internal constant SLOT = 0x8383e4fbe2968b6d6addaf33d96e8f00f9705f564d69cf6e8c969ec6c9f87b34;

    function get() internal view returns (uint256 count) {
        assembly ("memory-safe") {
            count := tload(SLOT)
        }
    }

    function increment() internal {
        assembly ("memory-safe") {
            tstore(SLOT, add(tload(SLOT), 1))
        }
    }

    function decrement() internal {
        assembly ("memory-safe") {
            tstore(SLOT, sub(tload(SLOT), 1))
        }
    }
}
