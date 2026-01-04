-- Create synonyms in workspace schema for MFA tokens table
-- This follows the existing pattern for other lib tables
-- Run this script as SYS user

-- Container context is handled by the calling script
-- The session will already be set to the correct container

-- Create synonym for lib_mfa_tokens table using dynamic SQL to avoid schema qualification issues
DECLARE
    v_sql VARCHAR2(4000);
BEGIN
    v_sql := 'CREATE OR REPLACE SYNONYM &workspace_schema..lib_mfa_tokens FOR LIB.lib_mfa_tokens';
    EXECUTE IMMEDIATE v_sql;
    DBMS_OUTPUT.PUT_LINE('Created synonym for lib_mfa_tokens in workspace schema');
END;
/

COMMIT;