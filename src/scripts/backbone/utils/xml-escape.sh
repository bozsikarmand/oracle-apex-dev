#!/bin/bash
################################################################################
# XML Escape Utility
# Escapes special characters for safe use in XML files
#
# XML Special Characters:
#   &  -> &amp;   (must be first!)
#   <  -> &lt;
#   >  -> &gt;
#   "  -> &quot;
#   '  -> &apos;
################################################################################

################################################################################
# Escape a string for safe use in XML
# Usage: xml_escape "string with <special> & 'chars'"
# Returns: escaped string via stdout
################################################################################
xml_escape() {
    local input="$1"

    # Order matters! & must be escaped first
    input="${input//&/&amp;}"
    input="${input//</&lt;}"
    input="${input//>/&gt;}"
    input="${input//\"/&quot;}"
    input="${input//\'/&apos;}"

    echo "$input"
}

################################################################################
# Escape a password for safe use in XML
# Also handles other problematic characters in passwords
# Usage: xml_escape_password "MyP@ss<word>&123"
################################################################################
xml_escape_password() {
    xml_escape "$1"
}

################################################################################
# Check if a string contains XML special characters
# Usage: if has_xml_special_chars "test<string"; then ...
# Returns: 0 if contains special chars, 1 if safe
################################################################################
has_xml_special_chars() {
    local input="$1"

    if [[ "$input" == *"&"* ]] || \
       [[ "$input" == *"<"* ]] || \
       [[ "$input" == *">"* ]] || \
       [[ "$input" == *'"'* ]] || \
       [[ "$input" == *"'"* ]]; then
        return 0
    fi
    return 1
}

################################################################################
# Validate password doesn't have problematic characters for Oracle/ORDS
# Usage: validate_password_chars "password"
# Returns: 0 if OK, 1 if has problematic chars (with warning)
################################################################################
validate_password_chars() {
    local password="$1"
    local has_problems=0

    # Check for XML special characters
    if has_xml_special_chars "$password"; then
        echo "[WARN] Password contains XML special characters (&, <, >, \", ')"
        echo "       These will be automatically escaped for ORDS configuration."
        has_problems=1
    fi

    # Check for characters that may cause shell escaping issues
    if [[ "$password" == *'$'* ]] || \
       [[ "$password" == *'`'* ]] || \
       [[ "$password" == *'\\'* ]]; then
        echo "[WARN] Password contains shell special characters (\$, \`, \\)"
        echo "       This may cause issues in some contexts."
        has_problems=1
    fi

    return $has_problems
}

################################################################################
# Main - for testing
################################################################################
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    case "$1" in
        --test)
            echo "Testing XML escape..."
            test_str='Password<with>&special"chars'"'"
            echo "Input:  $test_str"
            echo "Output: $(xml_escape "$test_str")"
            echo ""
            echo "Testing special char detection..."
            if has_xml_special_chars "safe_password123"; then
                echo "safe_password123: HAS special chars (wrong!)"
            else
                echo "safe_password123: No special chars (correct)"
            fi
            if has_xml_special_chars "unsafe<password"; then
                echo "unsafe<password: HAS special chars (correct)"
            else
                echo "unsafe<password: No special chars (wrong!)"
            fi
            ;;
        --escape)
            if [ -z "$2" ]; then
                echo "Usage: $0 --escape <string>"
                exit 1
            fi
            xml_escape "$2"
            ;;
        *)
            echo "XML Escape Utility"
            echo ""
            echo "Usage:"
            echo "  $0 --test              Run tests"
            echo "  $0 --escape <string>   Escape a string"
            echo ""
            echo "In scripts:"
            echo "  source xml-escape.sh"
            echo "  escaped=\$(xml_escape \"\$password\")"
            ;;
    esac
fi
