#!/bin/bash
################################################################################
# Oracle Password Decryption Wrapper
#
# This script decrypts the Oracle password from encrypted secrets and sets
# the ORACLE_PWD environment variable for Oracle Database startup.
#
# Used by Oracle GitHub-built images to support encrypted secrets
# (same as Oracle Container Registry images).
#
# Secrets expected:
#   /run/secrets/oracle_pwd         - RSA encrypted password
#   /run/secrets/oracle_pwd_privkey - RSA private key for decryption
################################################################################

set -e

ORACLE_PWD_SECRET="/run/secrets/oracle_pwd"
ORACLE_PWD_PRIVKEY="/run/secrets/oracle_pwd_privkey"

# Function to decrypt password
decrypt_oracle_password() {
    # Check if encrypted secrets exist
    if [ -f "$ORACLE_PWD_SECRET" ] && [ -f "$ORACLE_PWD_PRIVKEY" ]; then
        echo "Decrypting Oracle password from encrypted secrets..."

        # Decrypt using private key
        ORACLE_PWD=$(openssl pkeyutl \
            -decrypt \
            -inkey "$ORACLE_PWD_PRIVKEY" \
            -in "$ORACLE_PWD_SECRET" 2>/dev/null)

        if [ -n "$ORACLE_PWD" ]; then
            export ORACLE_PWD
            echo "Oracle password decrypted successfully"
            return 0
        else
            echo "ERROR: Failed to decrypt Oracle password"
            return 1
        fi

    # Check if plaintext secret exists (fallback)
    elif [ -f "$ORACLE_PWD_SECRET" ]; then
        echo "Reading Oracle password from plaintext secret..."
        ORACLE_PWD=$(cat "$ORACLE_PWD_SECRET")

        if [ -n "$ORACLE_PWD" ]; then
            export ORACLE_PWD
            echo "Oracle password loaded from plaintext secret"
            return 0
        else
            echo "ERROR: Oracle password secret is empty"
            return 1
        fi

    # Check if ORACLE_PWD is already set (environment variable)
    elif [ -n "$ORACLE_PWD" ]; then
        echo "Using Oracle password from environment variable"
        return 0

    else
        echo "ERROR: No Oracle password found!"
        echo "Expected one of:"
        echo "  - Encrypted: $ORACLE_PWD_SECRET + $ORACLE_PWD_PRIVKEY"
        echo "  - Plaintext: $ORACLE_PWD_SECRET"
        echo "  - Environment: ORACLE_PWD"
        return 1
    fi
}

# If script is sourced, just define the function
# If executed directly, run the decryption and exec the provided command
if [ "${BASH_SOURCE[0]}" == "${0}" ]; then
    decrypt_oracle_password || exit 1

    # If arguments provided, exec them with the decrypted password
    if [ $# -gt 0 ]; then
        exec "$@"
    fi
fi
