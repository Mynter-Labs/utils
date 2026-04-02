// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

library WordBoolLib {
    function set(bytes32 w, bytes32 m) internal pure returns (bytes32 r) {
        assembly { r := or(w, m) }
    }

    function clear(bytes32 w, bytes32 m) internal pure returns (bytes32 r) {
        assembly { r := and(w, not(m)) }
    }

    function toggle(bytes32 w, bytes32 m) internal pure returns (bytes32 r) {
        assembly { r := xor(w, m) }
    }

    function isSet(bytes32 w, bytes32 m) internal pure returns (bool r) {
        assembly { r := iszero(iszero(and(w, m))) }
    }

    function setTo(bytes32 w, bytes32 m, bool v) internal pure returns (bytes32 r) {
        assembly {
            r := or(and(w, not(m)), mul(m, v))
        }
    }
}
