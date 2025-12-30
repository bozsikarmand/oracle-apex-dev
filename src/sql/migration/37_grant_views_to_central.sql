-- Grant permissions on views to workspace schema
-- Description: Grants SELECT on all session and theme views
-- Created: 2025-10-23

PROMPT ======================================
PROMPT Granting permissions on views to &workspace_schema
PROMPT ======================================

-- Grant SELECT privileges on views to workspace schema
GRANT SELECT ON LIB.LIB_THEME_LIST_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_RPT_ADM_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_RPT_ADM_CURR_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_RPT_ADM_PREV_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_RPT_USER_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_RPT_USER_CURR_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_RPT_USER_PREV_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_SESSION_ALL_ADM_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_SESSION_ALL_V TO &workspace_schema;
GRANT SELECT ON LIB.LIB_USER_SESSION_SESSION_V TO &workspace_schema;

PROMPT ✓ View permissions granted successfully
PROMPT ======================================

COMMIT;
