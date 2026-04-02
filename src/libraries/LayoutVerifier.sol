// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

library LayoutVerifier {
    error MaskNotContiguous();
    error OffsetMismatch();
    error MaskOverflow();
    error MasksOverlap();
    error UnexpectedBitsSet();

    // --- 1. Verifica que el mask sea contiguo ---
    function isContiguous(bytes32 m) internal pure returns (bool ok) {
        assembly {
            // x & (x + 1) == 0  <=>  x es del tipo 0b111...111
            let x := m
            ok := iszero(and(x, add(x, 1)))
        }
    }

    // --- 2. Calcula offset (ctz) ---
    function offsetOf(bytes32 m) internal pure returns (uint8 o) {
        assembly {
            let x := m
            o := 0

            // count trailing zeros (simple loop)
            for {} and(iszero(and(x, 1)), lt(o, 256)) {} {
                x := shr(1, x)
                o := add(o, 1)
            }
        }
    }

    // --- 3. Calcula bits (longitud del campo) ---
    function widthOf(bytes32 m) internal pure returns (uint8 w) {
        assembly {
            let x := m
            w := 0
            for {} gt(x, 0) {} {
                x := shr(1, x)
                w := add(w, 1)
            }
        }
    }

    // --- 4. Verifica mask completo ---
    function validateMask(bytes32 m, uint8 expectedOffset) internal pure {
        if (m == bytes32(0)) revert MaskOverflow();

        uint8 o = offsetOf(m);
        if (o != expectedOffset) revert OffsetMismatch();

        // normaliza
        bytes32 normalized = m >> o;

        if (!isContiguous(normalized)) revert MaskNotContiguous();
    }

    // --- 5. Verifica que no haya overlaps ---
    function validateNoOverlap(bytes32[] memory masks) internal pure {
        bytes32 acc;

        for (uint256 i = 0; i < masks.length; i++) {
            bytes32 m = masks[i];

            if ((acc & m) != 0) revert MasksOverlap();

            acc |= m;
        }
    }

    // --- 6. Verifica que no haya bits fuera del layout ---
    function validateNoUnexpectedBits(bytes32 w, bytes32 combinedMask) internal pure {
        if ((w & ~combinedMask) != 0) revert UnexpectedBitsSet();
    }
}
