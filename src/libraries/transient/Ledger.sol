// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {OpenCount} from "./OpenCount.sol";

/**
 * @title Ledger
 * @notice Transient double-entry bookkeeping for ERC20 obligations.
 *
 *
 *   Traditional approach: every operation calls ERC20.transfer / transferFrom
 *   immediately. A sequence deposit + borrow + swap = 3 external ERC20 calls
 *   per token direction = ~15,000 gas in external state writes.
 *
 *   With Ledger: all obligations accumulate as transient int128 entries.
 *   At the end of execute(), the net obligation per token is settled once.
 *   A sequence deposit(USDC,1000) + swap(USDC→DAI,100) = net USDC +1100,
 *   resolved with 1 ERC20.transferFrom instead of 2.
 *
 *  SIGN CONVENTION
 *
 *   entry > 0  →  account owes the singleton  (must call settle)
 *   entry < 0  →  singleton owes the account  (can call take)
 *   entry = 0  →  no obligation
 *
 *  SLOT
 *
 *   slot = keccak256(abi.encode("ProtocolLedger.v1", token, account))
 *
 *   Three-part key: namespace + token + account.
 *   The namespace "ProtocolLedger.v1" makes every slot unique to this
 *   protocol and version. No collision with Solidity storage variables,
 *   Uniswap slots, or any other protocol.
 *   v1 tag enables clean slot migration if semantics change in v2.
 *
 *  OPERATIONS THAT WRITE TO LEDGER
 *
 *   deposit(token, amount)   → debit(token, user, amount)
 *   withdraw(token, amount)  → credit(token, user, amount)
 *   borrow(token, amount)    → credit(token, user, amount)
 *   repay(token, amount)     → debit(token, user, amount)
 *   swap tokenIn             → debit(tokenIn,  user, amountIn)
 *   swap tokenOut            → credit(tokenOut, user, amountOut)
 *
 *   addLiquidity, removeLiquidity, harvest → no Ledger writes (internal only)
 */
library Ledger {
    //  Slot

    error OverPayment();
    error OverTake();

    function _slot(address token, address account) internal pure returns (bytes32 s) {
        // Three-part namespaced key — uniquely ours
        s = keccak256(abi.encode(bytes32("ProtocolLedger.v1"), token, account));
    }

    //  Read

    /**
     * @notice Current entry for (token, account).
     *   Positive: account owes. Negative: singleton owes. Zero: settled.
     */
    function entry(address token, address account) internal view returns (int128 val) {
        bytes32 s = _slot(token, account);
        assembly ("memory-safe") {
            val := tload(s)
        }
    }

    //  Core write

    /**
     * @notice Apply a signed delta to (token, account).
     *         Maintains OpenCount for settlement enforcement.
     *
     *   0 → nonzero : OpenCount.increment()  (new obligation)
     *   nonzero → 0 : OpenCount.decrement()  (obligation resolved)
     */
    function _adjust(address token, address account, int128 delta) private returns (int128 prev, int128 next) {
        bytes32 s = _slot(token, account);
        assembly ("memory-safe") { prev := tload(s) }

        next = prev + delta;

        if (prev == 0 && next != 0) OpenCount.increment();
        else if (prev != 0 && next == 0) OpenCount.decrement();

        assembly ("memory-safe") { tstore(s, next) }
    }

    //  Semantic API

    /**
     * @notice Account incurs obligation toward singleton.
     *   Used by: deposit, repay, swap tokenIn.
     */
    function debit(address token, address account, uint128 amount) internal {
        _adjust(token, account, int128(amount));
    }

    /**
     * @notice Singleton incurs obligation toward account.
     *   Used by: withdraw, borrow, swap tokenOut.
     */
    function credit(address token, address account, uint128 amount) internal {
        _adjust(token, account, -int128(amount));
    }

    //  Settlement API

    /**
     * @notice Account delivers `amount` of token to the singleton.
     *         Called by Protocol.settle() after ERC20.transferFrom.
     *         Reduces a positive entry. Reverts if it would go negative
     *         (overpayment — account sent more than owed).
     */
    function settle(address token, address account, uint128 amount) internal {
        (, int128 next) = _adjust(token, account, -int128(amount));
        if (next < 0) revert OverPayment();
    }

    /**
     * @notice Singleton delivers `amount` of token to account.
     *         Called by Protocol.take() after ERC20.transfer.
     *         Reduces a negative entry. Reverts if it would go positive
     *         (overtake — singleton sent more than owed).
     */
    function take(address token, address account, uint128 amount) internal {
        (, int128 next) = _adjust(token, account, int128(amount));
        if (next > 0) revert OverTake();
    }
}
