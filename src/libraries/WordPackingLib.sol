// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Test.sol";

/**
 * @title  WordPackingLib (mask + offset as params)
 *
 * The caller precomputes both mask and offset once — e.g. as
 * constants — and passes them to every pack / unpack call.
 *
 * Hot path for every type:
 *   pack:   or( and(w, not(mask)), and(shl(offset, p), mask) )   4 opcodes
 *   unpack: shr( offset, and(w, mask) )                          2 opcodes
 *
 */
library WordPackingLib {
    // mask() — call once per field, store as immutable or constant

    function mask(uint8 bits, uint8 offset) internal pure returns (bytes32 m) {
        assembly {
            m := shl(offset, sub(shl(bits, 1), 1))
        }
    }

    // address  (160 bits)

    function packAddress(bytes32 w, address p, bytes32 m, uint8 offset) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(shl(offset, p), m))
        }
    }

    function unpackAddress(bytes32 w, bytes32 m, uint8 offset) internal pure returns (address p) {
        assembly {
            p := shr(offset, and(w, m))
        }
    }

    // bool  (1 bit) — mask IS the shifted bit, offset not needed

    function packBool(bytes32 w, bool p, bytes32 m) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), mul(m, p))
        }
    }

    function toggleBool(bytes32 w, bytes32 m) internal pure returns (bytes32 r) {
        assembly {
            r := xor(w, m)
        }
    }

    function unpackBool(bytes32 w, bytes32 m) internal pure returns (bool p) {
        assembly {
            p := iszero(iszero(and(w, m)))
        }
    }

    // uintN  (generic)

    function packUint(bytes32 w, uint256 p, bytes32 m, uint8 offset) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(shl(offset, p), m))
        }
    }

    function unpackUint(bytes32 w, bytes32 m, uint8 offset) internal pure returns (uint256 p) {
        assembly {
            p := shr(offset, and(w, m))
        }
    }

    // intN  (generic — sign-extending unpack via SAR)
    //
    // bits is only needed here to drive the SAR sign-extension.
    // Pass it alongside mask and offset.

    function packInt(bytes32 w, int256 p, bytes32 m, uint8 offset) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), and(shl(offset, p), m))
        }
    }

    function unpackInt(bytes32 w, bytes32 m, uint8 offset, uint8 bits) internal pure returns (int256 p) {
        assembly {
            let raw := shr(offset, and(w, m))
            let shifted := shl(sub(256, bits), raw)
            p := sar(sub(256, bits), shifted)
        }
    }

    // bytesN  (N = 1…31)
    //
    // bits is needed to normalise the left-aligned bytesN value.

    function packBytesN(bytes32 w, bytes32 p, bytes32 m, uint8 offset, uint8 bits) internal pure returns (bytes32 r) {
        assembly {
            let norm := shr(sub(256, bits), p)
            r := or(and(w, not(m)), and(shl(offset, norm), m))
        }
    }

    function unpackBytesN(bytes32 w, bytes32 m, uint8 offset, uint8 bits) internal pure returns (bytes32 p) {
        assembly {
            let raw := shr(offset, and(w, m))
            p := shl(sub(256, bits), raw)
        }
    }

    // bytes32  (256 bits) — full word replace

    function packBytes32(
        bytes32,
        /* w */
        bytes32 p,
        uint256,
        /* m */
        uint8 /* offset */
    )
        internal
        pure
        returns (bytes32 r)
    {
        assembly {
            r := p
        }
    }

    function unpackBytes32(
        bytes32 w,
        uint256,
        /* m */
        uint8 /* offset */
    )
        internal
        pure
        returns (bytes32 p)
    {
        assembly {
            p := w
        }
    }

    // Typed wrappers — uintN

    function packUint8(bytes32 w, uint8 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packUint(w, p, m, o);
    }

    function packUint16(bytes32 w, uint16 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packUint(w, p, m, o);
    }

    function packUint32(bytes32 w, uint32 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packUint(w, p, m, o);
    }

    function packUint64(bytes32 w, uint64 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packUint(w, p, m, o);
    }

    function packUint128(bytes32 w, uint128 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packUint(w, p, m, o);
    }

    function packUint256(bytes32 w, uint256 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packUint(w, p, m, o);
    }

    function unpackUint8(bytes32 w, bytes32 m, uint8 o) internal pure returns (uint8) {
        return uint8(unpackUint(w, m, o));
    }

    function unpackUint16(bytes32 w, bytes32 m, uint8 o) internal pure returns (uint16) {
        return uint16(unpackUint(w, m, o));
    }

    function unpackUint32(bytes32 w, bytes32 m, uint8 o) internal pure returns (uint32) {
        return uint32(unpackUint(w, m, o));
    }

    function unpackUint64(bytes32 w, bytes32 m, uint8 o) internal pure returns (uint64) {
        return uint64(unpackUint(w, m, o));
    }

    function unpackUint128(bytes32 w, bytes32 m, uint8 o) internal pure returns (uint128) {
        return uint128(unpackUint(w, m, o));
    }

    function unpackUint256(bytes32 w, bytes32 m, uint8 o) internal pure returns (uint256) {
        return unpackUint(w, m, o);
    }

    // Typed wrappers — intN

    function packInt8(bytes32 w, int8 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packInt(w, p, m, o);
    }

    function packInt16(bytes32 w, int16 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packInt(w, p, m, o);
    }

    function packInt32(bytes32 w, int32 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packInt(w, p, m, o);
    }

    function packInt64(bytes32 w, int64 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packInt(w, p, m, o);
    }

    function packInt128(bytes32 w, int128 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packInt(w, p, m, o);
    }

    function packInt256(bytes32 w, int256 p, bytes32 m, uint8 o) internal pure returns (bytes32) {
        return packInt(w, p, m, o);
    }

    function unpackInt8(bytes32 w, bytes32 m, uint8 o) internal pure returns (int8) {
        return int8(unpackInt(w, m, o, 8));
    }

    function unpackInt16(bytes32 w, bytes32 m, uint8 o) internal pure returns (int16) {
        return int16(unpackInt(w, m, o, 16));
    }

    function unpackInt32(bytes32 w, bytes32 m, uint8 o) internal pure returns (int32) {
        return int32(unpackInt(w, m, o, 32));
    }

    function unpackInt64(bytes32 w, bytes32 m, uint8 o) internal pure returns (int64) {
        return int64(unpackInt(w, m, o, 64));
    }

    function unpackInt128(bytes32 w, bytes32 m, uint8 o) internal pure returns (int128) {
        return int128(unpackInt(w, m, o, 128));
    }

    function unpackInt256(bytes32 w, bytes32 m, uint8 offset) internal pure returns (int256 p) {
        assembly {
            p := shr(offset, and(w, m))
        }
    }
}

// --- HARNESS ---

contract WordPackingLibHarness {
    using WordPackingLib for bytes32;

    function mask(uint8 bits, uint8 offset) external pure returns (bytes32) {
        return WordPackingLib.mask(bits, offset);
    }

    function packUint(bytes32 w, uint256 p, bytes32 m, uint8 offset) external pure returns (bytes32) {
        return w.packUint(p, m, offset);
    }

    function unpackUint(bytes32 w, bytes32 m, uint8 offset) external pure returns (uint256) {
        return w.unpackUint(m, offset);
    }
}

// --- TEST SUITE (CONTAMINATION CHECK) ---

contract WordPackingLibTest is Test {
    WordPackingLibHarness harness;

    function setUp() public {
        harness = new WordPackingLibHarness();
    }

    /**
     * @notice Test de no-contaminación (Anti-contaminación por diseño).
     * Si intentamos meter un valor de 256 bits en un slot de 8 bits,
     * el resto del word debe permanecer intacto.
     */
    function testFuzz_NoContamination(uint256 largeValue, bytes32 originalWord, uint8 offset) public view {
        // Configuramos un campo de 8 bits en una posición aleatoria
        offset = uint8(bound(offset, 0, 248));
        bytes32 m = harness.mask(8, offset);

        // Empaquetamos el valor potencialmente gigante
        bytes32 result = harness.packUint(originalWord, largeValue, m, offset);

        // El valor recuperado debe ser el valor truncado (silent overflow)
        uint8 expectedTruncated = uint8(largeValue);
        assertEq(uint8(harness.unpackUint(result, m, offset)), expectedTruncated);

        // CRUCIAL: Todo lo que NO esté en la máscara 'm' debe ser igual al 'originalWord'
        bytes32 resultOutsideMask = result & ~m;
        bytes32 originalOutsideMask = originalWord & ~m;
        assertEq(resultOutsideMask, originalOutsideMask, "Contamination detected!");
    }
}
