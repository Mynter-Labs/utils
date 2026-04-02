// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Test.sol";

library WordMath {
    // Panic(uint256)
    bytes4 private constant PANIC = 0x4e487b71;
    uint256 private constant OVERFLOW = 0x11;

    // =========================================================
    // ===================== UINT (WORD) =======================
    // =========================================================

    function addUint(bytes32 w, uint256 v, bytes32 m, uint8 o) internal pure returns (bytes32 r) {
        assembly {
            let field := and(w, m)
            let delta := shl(o, v)
            let res := add(field, delta)

            // overflow si:
            // 1) wrap global
            // 2) sale del mask
            if or(lt(res, field), iszero(eq(and(res, m), res))) {
                mstore(0x00, PANIC)
                mstore(0x04, OVERFLOW)
                revert(0x00, 0x24)
            }

            r := or(and(w, not(m)), res)
        }
    }

    function subUint(bytes32 w, uint256 v, bytes32 m, uint8 o) internal pure returns (bytes32 r) {
        assembly {
            let field := and(w, m)
            let delta := shl(o, v)

            if lt(field, delta) {
                mstore(0x00, PANIC)
                mstore(0x04, OVERFLOW)
                revert(0x00, 0x24)
            }

            let res := sub(field, delta)
            r := or(and(w, not(m)), res)
        }
    }

    // ---------------- UNCHECKED (OPTIMAL PATH) ----------------

    function addUintUnchecked(bytes32 w, uint256 v, bytes32 m, uint8 o) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(add(w, shl(o, v)), m))
        }
    }

    function subUintUnchecked(bytes32 w, uint256 v, bytes32 m, uint8 o) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(sub(w, shl(o, v)), m))
        }
    }

    // =========================================================
    // ===================== INT (WORD) =========================
    // =========================================================

    function addInt(bytes32 w, int256 v, bytes32 m, uint8 o, uint8 bits) internal pure returns (bytes32 r) {
        assembly {
            let shift := sub(256, bits)
            let raw := shr(o, and(w, m))
            let x := sar(shift, shl(shift, raw))

            let z := add(x, v)

            // overflow signed
            if or(and(sgt(v, 0), slt(z, x)), and(slt(v, 0), sgt(z, x))) {
                mstore(0x00, PANIC)
                mstore(0x04, OVERFLOW)
                revert(0x00, 0x24)
            }

            // cabe en bits
            if iszero(eq(z, sar(shift, shl(shift, z)))) {
                mstore(0x00, PANIC)
                mstore(0x04, OVERFLOW)
                revert(0x00, 0x24)
            }

            r := or(and(w, not(m)), and(shl(o, z), m))
        }
    }

    function subInt(bytes32 w, int256 v, bytes32 m, uint8 o, uint8 bits) internal pure returns (bytes32 r) {
        assembly {
            let shift := sub(256, bits)
            let raw := shr(o, and(w, m))
            let x := sar(shift, shl(shift, raw))

            let z := sub(x, v)

            if or(and(slt(v, 0), slt(z, x)), and(sgt(v, 0), sgt(z, x))) {
                mstore(0x00, PANIC)
                mstore(0x04, OVERFLOW)
                revert(0x00, 0x24)
            }

            if iszero(eq(z, sar(shift, shl(shift, z)))) {
                mstore(0x00, PANIC)
                mstore(0x04, OVERFLOW)
                revert(0x00, 0x24)
            }

            r := or(and(w, not(m)), and(shl(o, z), m))
        }
    }

    // ---------------- UNCHECKED INT ----------------

    function addIntUnchecked(bytes32 w, int256 v, bytes32 m, uint8 o) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(add(w, shl(o, v)), m))
        }
    }

    function subIntUnchecked(bytes32 w, int256 v, bytes32 m, uint8 o) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(sub(w, shl(o, v)), m))
        }
    }
}

contract WordMathHarness {
    using WordMath for bytes32;

    function addUint(bytes32 w, uint256 v, bytes32 m, uint8 o) external pure returns (bytes32) {
        return w.addUint(v, m, o);
    }

    function subUint(bytes32 w, uint256 v, bytes32 m, uint8 o) external pure returns (bytes32) {
        return w.subUint(v, m, o);
    }

    function addInt(bytes32 w, int256 v, bytes32 m, uint8 o, uint8 bits) external pure returns (bytes32) {
        return w.addInt(v, m, o, bits);
    }
}

contract WordMathTest is Test {
    WordMathHarness harness;

    bytes32 constant MASK_32 = 0x000000000000000000000000000000000000000000000000ffffffff00000000;
    uint8 constant OFFSET = 32;
    uint8 constant BITS = 32;

    function setUp() public {
        harness = new WordMathHarness();
    }

    // --- UINT TESTS ---

    function testFuzz_AddUint(uint32 initial, uint32 increment) public {
        bytes32 w = bytes32(uint256(initial) << OFFSET);
        uint256 expectedSum = uint256(initial) + uint256(increment);

        if (expectedSum > type(uint32).max) {
            // Panic(0x11) is the standard for Overflow
            vm.expectRevert();
            harness.addUint(w, increment, MASK_32, OFFSET);
        } else {
            bytes32 result = harness.addUint(w, increment, MASK_32, OFFSET);
            assertEq(uint32(uint256(result >> OFFSET)), uint32(expectedSum));
        }
    }

    function testFuzz_SubUint(uint32 initial, uint32 decrement) public {
        bytes32 w = bytes32(uint256(initial) << OFFSET);
        if (decrement > initial) {
            vm.expectRevert();
            harness.subUint(w, decrement, MASK_32, OFFSET);
        } else {
            bytes32 result = harness.subUint(w, decrement, MASK_32, OFFSET);
            assertEq(uint32(uint256(result >> OFFSET)), initial - decrement);
        }
    }

    // --- INT TESTS ---

    function testFuzz_AddInt(int32 initial, int32 increment) public {
        // Prepare word with initial value packed
        bytes32 w = (bytes32(uint256(int256(initial))) << OFFSET) & MASK_32;
        int256 expected = int256(initial) + int256(increment);

        if (expected > type(int32).max || expected < type(int32).min) {
            vm.expectRevert();
            harness.addInt(w, increment, MASK_32, OFFSET, BITS);
        } else {
            bytes32 result = harness.addInt(w, increment, MASK_32, OFFSET, BITS);
            // Sign extend result for comparison
            int32 actual = int32(int256(uint256(result >> OFFSET)));
            assertEq(actual, int32(expected));
        }
    }
}
