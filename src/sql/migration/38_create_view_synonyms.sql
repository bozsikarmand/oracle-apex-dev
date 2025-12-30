-- Create synonyms for views in workspace schema
-- Description: Creates synonyms in workspace schema for transparent access to LIB views
-- Created: 2025-10-23

PROMPT ======================================
PROMPT Creating view synonyms in &workspace_schema
PROMPT ======================================

SET SERVEROUTPUT ON;

-- Create synonyms under the workspace schema using dynamic SQL
DECLARE
    v_sql VARCHAR2(1000);
    v_count INTEGER;
    TYPE t_synonyms IS TABLE OF VARCHAR2(100);
    l_synonyms t_synonyms := t_synonyms(
        'LIB_THEME_LIST_V',
        'LIB_USER_SESSION_RPT_ADM_V',
        'LIB_USER_SESSION_RPT_ADM_CURR_V',
        'LIB_USER_SESSION_RPT_ADM_PREV_V',
        'LIB_USER_SESSION_RPT_USER_V',
        'LIB_USER_SESSION_RPT_USER_CURR_V',
        'LIB_USER_SESSION_RPT_USER_PREV_V',
        'LIB_USER_SESSION_SESSION_ALL_ADM_V',
        'LIB_USER_SESSION_SESSION_ALL_V',
        'LIB_USER_SESSION_SESSION_V'
    );
BEGIN
    FOR i IN 1..l_synonyms.COUNT LOOP
        -- Create synonym
        v_sql := 'CREATE OR REPLACE SYNONYM &workspace_schema..' || l_synonyms(i) ||
                 ' FOR LIB.' || l_synonyms(i);
        EXECUTE IMMEDIATE v_sql;
        DBMS_OUTPUT.PUT_LINE('Created synonym &workspace_schema..' || l_synonyms(i));

        -- Verify the synonym was created
        SELECT COUNT(*) INTO v_count
        FROM dba_synonyms
        WHERE owner = UPPER('&workspace_schema')
          AND UPPER(synonym_name) = UPPER(l_synonyms(i));

        IF v_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('ERROR: ' || '&workspace_schema' || '.' || l_synonyms(i) || ' synonym not found');
            RAISE_APPLICATION_ERROR(-20001, 'Failed to create ' || l_synonyms(i) || ' synonym');
        ELSE
            DBMS_OUTPUT.PUT_LINE('OK: ' || '&workspace_schema' || '.' || l_synonyms(i) || ' synonym exists');
        END IF;
    END LOOP;
END;
/

PROMPT ✓ All view synonyms created successfully
PROMPT ======================================

COMMIT;
