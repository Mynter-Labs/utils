// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Test.sol";

library Math {
    error MathOverflow();
    error DivisionByZero();

    /// @notice floor(a * b / d)
    ///
    ///         Uses the standard Solidity overflow check: if a * b would
    ///         overflow uint256 we check via the identity
    ///           (a * b) / a == b  ↔  no overflow
    ///         before performing the division.
    ///
    /// @param  a  Multiplicand
    /// @param  b  Multiplier
    /// @param  d  Divisor (must be > 0)
    /// @return r  floor(a * b / d)
    function mulDivFloor(
        uint256 a,
        uint256 b,
        uint256 d
    ) internal pure returns (uint256 r) {
        if (d == 0) revert DivisionByZero();
        if (a == 0 || b == 0) return 0;

        // Overflow check for a * b
        unchecked {
            uint256 product = a * b;
            if (product / a != b) revert MathOverflow();
            r = product / d;
        }
    }

    /// @notice ceil(a * b / d)  =  floor((a * b + d - 1) / d)
    ///
    ///         An additional overflow check guards the +d-1 step: if
    ///         product == type(uint256).max and d == 1, the +d-1 would
    ///         itself overflow.  We detect this via a second check.
    ///
    /// @param  a  Multiplicand
    /// @param  b  Multiplier
    /// @param  d  Divisor (must be > 0)
    /// @return r  ceil(a * b / d)
    function mulDivCeil(
        uint256 a,
        uint256 b,
        uint256 d
    ) internal pure returns (uint256 r) {
        if (d == 0) revert DivisionByZero();
        if (a == 0 || b == 0) return 0;

        unchecked {
            uint256 product = a * b;
            if (product / a != b) revert MathOverflow();

            // ceil: add (d-1) before dividing, guard second overflow
            uint256 numerator = product + (d - 1);
            if (numerator < product) revert MathOverflow(); // wrapped
            r = numerator / d;
        }
    }
}

// ============================================================
//   HARNESS
// ============================================================

contract MathHarness {

    function mulDivFloor(uint256 a, uint256 b, uint256 d) external pure returns (uint256) {
        return Math.mulDivFloor(a, b, d);
    }

    function mulDivCeil(uint256 a, uint256 b, uint256 d) external pure returns (uint256) {
        return Math.mulDivCeil(a, b, d);
    }
}

// ============================================================
//   TESTS
// ============================================================

contract MathTest is Test {
    MathHarness h;

    uint256 constant WAD = 1e18;
    uint256 constant BPS = 10_000;

    function setUp() public {
        h = new MathHarness();
    }

    // ============================================================
    //   A. mulDivFloor — primitive
    // ============================================================

    function test_mulDivFloor_exact() public view {
        assertEq(h.mulDivFloor(6, 4, 3), 8);
    }

    function test_mulDivFloor_truncates() public view {
        // floor(10 * 1 / 3) = 3, not 4
        assertEq(h.mulDivFloor(10, 1, 3), 3);
    }

    function test_mulDivFloor_zeroNumerator() public view {
        assertEq(h.mulDivFloor(0, 999, 7), 0);
        assertEq(h.mulDivFloor(999, 0, 7), 0);
    }

    function test_mulDivFloor_divisorOne() public view {
        assertEq(h.mulDivFloor(12345, 1, 1), 12345);
    }

    function test_mulDivFloor_divisionByZero_reverts() public {
        vm.expectRevert(Math.DivisionByZero.selector);
        h.mulDivFloor(1, 1, 0);
    }

    function test_mulDivFloor_overflow_reverts() public {
        vm.expectRevert(Math.MathOverflow.selector);
        h.mulDivFloor(type(uint256).max, 2, 1);
    }

    function test_fuzz_mulDivFloor_noOvershoot(uint128 a, uint128 b, uint128 d) public view {
        vm.assume(d > 0);
        uint256 r = h.mulDivFloor(a, b, d);
        // floor result must satisfy: r * d <= a * b  (modulo no-overflow)
        // We only check proportionality for small values to avoid overflow in this check
        if (uint256(a) * b <= type(uint256).max / 2) {
            assertLe(r * d, uint256(a) * b);
        }
    }

    function test_fuzz_mulDivFloor_vs_mulDivCeil(uint128 a, uint128 b, uint16 d) public view {
        vm.assume(d > 0);
        uint256 floor = h.mulDivFloor(a, b, d);
        uint256 ceil = h.mulDivCeil(a, b, d);
        assertLe(floor, ceil, "floor must be <= ceil");
        // differ by at most 1
        assertLe(ceil - floor, 1, "ceil - floor must be 0 or 1");
    }

    // ============================================================
    //   B. mulDivCeil — primitive
    // ============================================================

    function test_mulDivCeil_exact() public view {
        // 6 * 4 / 3 = 8 exactly → ceil == floor
        assertEq(h.mulDivCeil(6, 4, 3), 8);
    }

    function test_mulDivCeil_roundsUp() public view {
        // ceil(10 / 3) = 4
        assertEq(h.mulDivCeil(10, 1, 3), 4);
    }

    function test_mulDivCeil_zeroNumerator() public view {
        assertEq(h.mulDivCeil(0, 999, 7), 0);
    }

    function test_mulDivCeil_divisorOne() public view {
        assertEq(h.mulDivCeil(12345, 1, 1), 12345);
    }

    function test_mulDivCeil_divisionByZero_reverts() public {
        vm.expectRevert(Math.DivisionByZero.selector);
        h.mulDivCeil(1, 1, 0);
    }

    function test_mulDivCeil_overflow_reverts() public {
        vm.expectRevert(Math.MathOverflow.selector);
        h.mulDivCeil(type(uint256).max, 2, 1);
    }

    function test_mulDivCeil_neverBelowFloor(uint64 a, uint64 b, uint32 d) public view {
        vm.assume(d > 0);
        assertGe(h.mulDivCeil(a, b, d), h.mulDivFloor(a, b, d));
    }
}
