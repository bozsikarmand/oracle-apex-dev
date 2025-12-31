-- Grant permissions on Oracle built-in packages to workspace schema
-- Description: Grants EXECUTE on DBMS_CRYPTO, UTL_RAW, UTL_URL, UTL_ENCODE
-- These are required for the custom PL/SQL packages to work
-- Run this script as SYS AS SYSDBA BEFORE installing packages
-- Created: 2025-12-30

-- Switch to PDB (required when connecting as SYSDBA via OS auth)
ALTER SESSION SET CONTAINER=FREEPDB1;

PROMPT ======================================
PROMPT Granting Oracle built-in package permissions to &workspace_schema
PROMPT ======================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- DBMS_CRYPTO - Required for:
-- - lib_crypto_pkg (hash, encrypt, decrypt, mac)
-- - lib_mfa_pkg (randombytes, hash, mac for TOTP)
-- - lib_password_generator_pkg (randombytes)
PROMPT Granting EXECUTE on DBMS_CRYPTO...
GRANT EXECUTE ON SYS.DBMS_CRYPTO TO &workspace_schema;

-- UTL_RAW - Required for:
-- - lib_crypto_pkg (cast_to_raw, cast_to_varchar2, substr, concat)
-- - lib_mfa_pkg (substr for byte operations)
-- - lib_password_generator_pkg (substr for random bytes)
PROMPT Granting EXECUTE on UTL_RAW...
GRANT EXECUTE ON SYS.UTL_RAW TO &workspace_schema;

-- UTL_URL - Required for:
-- - lib_mfa_pkg (escape for TOTP URI generation)
PROMPT Granting EXECUTE on UTL_URL...
GRANT EXECUTE ON SYS.UTL_URL TO &workspace_schema;

-- UTL_ENCODE - Required for:
-- - lib_crypto_pkg (base64_encode, base64_decode)
PROMPT Granting EXECUTE on UTL_ENCODE...
GRANT EXECUTE ON SYS.UTL_ENCODE TO &workspace_schema;

-- DBMS_LOB - Required for:
-- - lib_util_pkg (getlength, createtemporary, converttoblob, converttoclob)
-- Note: Usually granted to PUBLIC, but explicitly grant to be safe
PROMPT Granting EXECUTE on DBMS_LOB...
BEGIN
    EXECUTE IMMEDIATE 'GRANT EXECUTE ON SYS.DBMS_LOB TO &workspace_schema';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -1927 THEN
            DBMS_OUTPUT.PUT_LINE('DBMS_LOB already granted (via PUBLIC)');
        ELSE
            RAISE;
        END IF;
END;
/

-- DBMS_UTILITY - Required for:
-- - Schema compilation (COMPILE_SCHEMA)
-- Note: Usually granted to PUBLIC
PROMPT Granting EXECUTE on DBMS_UTILITY...
BEGIN
    EXECUTE IMMEDIATE 'GRANT EXECUTE ON SYS.DBMS_UTILITY TO &workspace_schema';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -1927 THEN
            DBMS_OUTPUT.PUT_LINE('DBMS_UTILITY already granted (via PUBLIC)');
        ELSE
            RAISE;
        END IF;
END;
/

-- DBMS_OUTPUT - Required for debug output
-- Note: Usually granted to PUBLIC
PROMPT Granting EXECUTE on DBMS_OUTPUT...
BEGIN
    EXECUTE IMMEDIATE 'GRANT EXECUTE ON SYS.DBMS_OUTPUT TO &workspace_schema';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -1927 THEN
            DBMS_OUTPUT.PUT_LINE('DBMS_OUTPUT already granted (via PUBLIC)');
        ELSE
            RAISE;
        END IF;
END;
/

PROMPT Oracle built-in package permissions granted successfully
PROMPT ======================================

COMMIT;
