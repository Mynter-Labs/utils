// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Test.sol";
import "../WordPackingLib.sol";
import "../WordMath.sol";

// ============================
// ===== TYPE DEFINITION ======
// ============================

type SimplePosition is bytes32;

using SimplePositionLib for SimplePosition global;

// ============================
// ===== LIBRARY LAYER ========
// ============================

library SimplePositionLib {
    using WordPackingLib for bytes32;
    using WordMath for bytes32;

    // Layout:
    // [ flag:1 | counter:63 | balance:192 ]

    uint8 constant BAL_OFF = 0;
    uint8 constant CNT_OFF = 192;
    uint8 constant FLAG_OFF = 255;

    bytes32 constant BAL_MASK = bytes32((uint256(1 << 192) - 1) << BAL_OFF);

    bytes32 constant CNT_MASK = bytes32((uint256(1 << 63) - 1) << CNT_OFF);

    bytes32 constant FLAG_MASK = bytes32(uint256(1) << FLAG_OFF);

    bytes32 constant ALL_MASK = BAL_MASK | CNT_MASK | FLAG_MASK;

    // -------- BALANCE (hot path → unchecked) --------

    function addBalance(SimplePosition p, uint256 v) internal pure returns (SimplePosition) {
        return SimplePosition.wrap(SimplePosition.unwrap(p).addUintUnchecked(v, BAL_MASK, BAL_OFF));
    }

    function subBalance(SimplePosition p, uint256 v) internal pure returns (SimplePosition) {
        return SimplePosition.wrap(SimplePosition.unwrap(p).subUintUnchecked(v, BAL_MASK, BAL_OFF));
    }

    function balance(SimplePosition p) internal pure returns (uint256) {
        return SimplePosition.unwrap(p).unpackUint(BAL_MASK, BAL_OFF);
    }

    // -------- COUNTER (checked path) --------

    function incCounter(SimplePosition p) internal pure returns (SimplePosition) {
        return SimplePosition.wrap(SimplePosition.unwrap(p).addUint(1, CNT_MASK, CNT_OFF));
    }

    function counter(SimplePosition p) internal pure returns (uint256) {
        return SimplePosition.unwrap(p).unpackUint(CNT_MASK, CNT_OFF);
    }

    // -------- FLAG --------

    function toggleFlag(SimplePosition p) internal pure returns (SimplePosition) {
        return SimplePosition.wrap(SimplePosition.unwrap(p).toggleBool(FLAG_MASK));
    }

    function flag(SimplePosition p) internal pure returns (bool) {
        return SimplePosition.unwrap(p).unpackBool(FLAG_MASK);
    }
}

// ============================
// ===== HARNESS ==============
// ============================

contract SimpleHarness {
    function addBalance(SimplePosition p, uint256 v) external pure returns (SimplePosition) {
        return p.addBalance(v);
    }

    function subBalance(SimplePosition p, uint256 v) external pure returns (SimplePosition) {
        return p.subBalance(v);
    }

    function incCounter(SimplePosition p) external pure returns (SimplePosition) {
        return p.incCounter();
    }

    function toggleFlag(SimplePosition p) external pure returns (SimplePosition) {
        return p.toggleFlag();
    }

    function balance(SimplePosition p) external pure returns (uint256) {
        return p.balance();
    }
}

// ============================
// ===== TEST =================
// ============================

contract SimplePositionTest is Test {
    SimpleHarness h;

    function setUp() public {
        h = new SimpleHarness();
    }

    // -------- VALIDATIONS --------

    function _validateNoOverlap(bytes32[] memory masks) internal pure {
        bytes32 acc;
        for (uint256 i; i < masks.length; i++) {
            require((acc & masks[i]) == 0, "OVERLAP");
            acc |= masks[i];
        }
    }

    function _validateNoContamination(bytes32 w, bytes32 mask) internal pure {
        require((w & ~mask) == 0, "DIRTY_BITS");
    }

    // -------- TESTS --------

    function test_layout() public pure {
        bytes32[] memory m = new bytes32[](3);
        m[0] = SimplePositionLib.BAL_MASK;
        m[1] = SimplePositionLib.CNT_MASK;
        m[2] = SimplePositionLib.FLAG_MASK;

        _validateNoOverlap(m);
    }

    function test_balance_flow() public pure {
        SimplePosition p;

        p = p.addBalance(100);
        p = p.addBalance(50);
        p = p.subBalance(20);

        assertEq(p.balance(), 130);
    }

    function test_counter_checked() public pure {
        SimplePosition p;

        for (uint256 i; i < 10; i++) {
            p = p.incCounter();
        }

        assertEq(p.counter(), 10);
    }

    function test_flag_toggle() public pure {
        SimplePosition p;

        p = p.toggleFlag();
        assertTrue(p.flag());

        p = p.toggleFlag();
        assertFalse(p.flag());
    }

    function test_fuzz_balance(uint192 x) public pure {
        SimplePosition p;

        p = p.addBalance(x);

        assertEq(p.balance(), x);
    }
}
