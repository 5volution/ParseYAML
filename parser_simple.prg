PROCEDURE SimpleParser()
    LOCAL cYAML := ;
        "martin:" + hb_eol() + ;
        "    name: Martin Jobson" + hb_eol() + ;
        "    job: Developer" + hb_eol() + ;
        "    skills:" + hb_eol() + ;
        "        - fortran" + hb_eol() + ;
        "        - lisp" + hb_eol() + ;
        "        - erlang"
    
    LOCAL hData := ParseSimpleYAML(cYAML)
    
    ? "HASH SIMPLES:"
    DisplaySimpleHash(hData)
    
    ?
    ? "JSON SIMPLES:"
    ? HashToJSON(hData)
    
    ?
    ? "CSV SIMPLES:"
    ? HashToCSV(hData)
    
RETURN

FUNCTION ParseSimpleYAML(cYAML)
    LOCAL hData := { => }
    LOCAL aLines := hb_ATokens(cYAML, hb_eol())
    LOCAL cLine, aParts, cKey, cValue
    LOCAL cCurrentSection, hCurrent
    
    FOR EACH cLine IN aLines
        cLine := ALLTRIM(cLine)
        
        IF EMPTY(cLine) .OR. LEFT(cLine, 1) == "#"
            LOOP
        ENDIF
        
        // Seção principal
        IF RIGHT(cLine, 1) == ":"
            cCurrentSection := LEFT(cLine, LEN(cLine) - 1)
            hData[cCurrentSection] := { => }
            hCurrent := hData[cCurrentSection]
            LOOP
        ENDIF
        
        // Array items
        IF LEFT(cLine, 2) == "- "
            IF "skills" $ cCurrentSection
                IF !"skills" IN hCurrent
                    hCurrent["skills"] := {}
                ENDIF
                AADD(hCurrent["skills"], ALLTRIM(SUBSTR(cLine, 3)))
            ENDIF
            LOOP
        ENDIF
        
        // Key: value pairs
        aParts := hb_ATokens(cLine, ":")
        IF LEN(aParts) >= 2
            cKey := ALLTRIM(aParts[1])
            cValue := ALLTRIM(SUBSTR(cLine, LEN(cKey) + 2))
            
            IF !EMPTY(cCurrentSection) .AND. cCurrentSection IN hData
                hCurrent[cKey] := cValue
            ELSE
                hData[cKey] := cValue
            ENDIF
        ENDIF
    NEXT
    
RETURN hData

FUNCTION DisplaySimpleHash(hData)
    LOCAL cKey, xValue
    
    FOR EACH cKey, xValue IN hData
        IF HB_ISHASH(xValue)
            ? cKey + ":"
            FOR EACH cKey, xValue IN xValue
                IF HB_ISARRAY(xValue)
                    ? "  " + cKey + ":"
                    AEVAL(xValue, {|v| ? "    - " + v })
                ELSE
                    ? "  " + cKey + ": " + xValue
                ENDIF
            NEXT
        ELSE
            ? cKey + ": " + xValue
        ENDIF
    NEXT
    
RETURN NIL

FUNCTION HashToJSON(hData)
    LOCAL cJSON := "{"
    LOCAL nCount := 0
    
    FOR EACH cKey, xValue IN hData
        nCount++
        
        IF HB_ISHASH(xValue)
            cJSON += '"' + cKey + '": ' + HashToJSON(xValue)
        ELSEIF HB_ISARRAY(xValue)
            cJSON += '"' + cKey + '": [' + ArrayToJSON(xValue) + "]"
        ELSE
            cJSON += '"' + cKey + '": "' + xValue + '"'
        ENDIF
        
        IF nCount < LEN(hData)
            cJSON += ", "
        ENDIF
    NEXT
    
    cJSON += "}"
    
RETURN cJSON

FUNCTION ArrayToJSON(aArray)
    LOCAL cJSON := ""
    LOCAL nCount := 0
    
    FOR EACH xValue IN aArray
        nCount++
        cJSON += '"' + xValue + '"'
        IF nCount < LEN(aArray)
            cJSON += ", "
        ENDIF
    NEXT
    
RETURN cJSON

FUNCTION HashToCSV(hData)
    LOCAL cCSV := "Path,Value" + hb_eol()
    
    AddHashToCSV(hData, "", @cCSV)
    
RETURN cCSV

FUNCTION AddHashToCSV(hData, cPath, cCSV)
    LOCAL cKey, xValue
    
    FOR EACH cKey, xValue IN hData
        IF HB_ISHASH(xValue)
            AddHashToCSV(xValue, IF(EMPTY(cPath), cKey, cPath + "." + cKey), @cCSV)
        ELSEIF HB_ISARRAY(xValue)
            AEVAL(xValue, {|v, i| cCSV += IF(EMPTY(cPath), cKey, cPath + "." + cKey) + ;
                   "[" + hb_ntos(i) + "]," + v + hb_eol() })
        ELSE
            cCSV += IF(EMPTY(cPath), cKey, cPath + "." + cKey) + "," + xValue + hb_eol()
        ENDIF
    NEXT
    
RETURN NIL