#include "hbclass.ch"
#include "fileio.ch"

PROCEDURE Main()
    LOCAL cYAML, hData, cJSON, cCSV
    
    ? "=== PARSER YAML PARA JSON, HASH E CSV ==="
    ?
    
    // YAML de exemplo
    cYAML := ;
        "# YAML" + hb_eol() + ;
        "martin:" + hb_eol() + ;
        "    name: Martin Jobson" + hb_eol() + ;
        "    job: Developer" + hb_eol() + ;
        "    skills:" + hb_eol() + ;
        "        - fortran" + hb_eol() + ;
        "        - lisp" + hb_eol() + ;
        "        - erlang" + hb_eol()
    
    ? "YAML ORIGINAL:"
    ? cYAML
    
    // Criar parser e processar
    LOCAL oParser
    oParser := YAMLParser():New()
    hData := oParser:ParseString(cYAML)
    
    ?
    ? "=== HASH ARRAY ==="
    oParser:DisplayHash(hData)
    
    ?
    ? "=== JSON ==="
    cJSON := oParser:ToJSON(hData)
    ? cJSON
    
    ?
    ? "=== CSV ==="
    cCSV := oParser:ToCSV(hData)
    ? cCSV
    
    ?
    ? "=== SALVANDO EM ARQUIVOS ==="
    oParser:SaveToFile(hData, "output")
    
    ?
    WAIT "Pressione qualquer tecla para sair..."
    
RETURN

// Classe principal do parser YAML
CLASS YAMLParser
    DATA nCurrentLine
    DATA aLines
    DATA cIndent
    
    METHOD New()
    METHOD ParseString(cYAML)
    METHOD ParseFile(cFileName)
    METHOD ToJSON(hData, nIndent)
    METHOD ToCSV(hData)
    METHOD SaveToFile(hData, cBaseName)
    METHOD DisplayHash(hData, cPrefix)
    
    // Métodos internos
    METHOD ParseNode(nStartLine, nLevel)
    METHOD GetIndentLevel(cLine)
    METHOD IsArrayItem(cLine)
    METHOD CleanValue(cValue)
    METHOD IsComment(cLine)
    METHOD IsEmptyLine(cLine)
ENDCLASS

METHOD New() CLASS YAMLParser
    ::nCurrentLine := 1
    ::aLines := {}
    ::cIndent := "    " // 4 espaços
RETURN SELF

METHOD ParseString(cYAML) CLASS YAMLParser
    ::aLines := hb_ATokens(cYAML, hb_eol())
    ::nCurrentLine := 1
RETURN ::ParseNode(1, 0)

METHOD ParseFile(cFileName) CLASS YAMLParser
    LOCAL cContent
    
    IF hb_FileExists(cFileName)
        cContent := hb_MemoRead(cFileName)
        RETURN ::ParseString(cContent)
    ENDIF
    
RETURN { => }

METHOD ParseNode(nStartLine, nLevel) CLASS YAMLParser
    LOCAL hNode := { => }
    LOCAL nLine := nStartLine
    LOCAL cLine, nCurrentIndent, cKey, cValue
    LOCAL aParts, cCleanLine, cNextLine, nNextIndent
    LOCAL aArray := {}
    LOCAL lIsArray := .F.
    
    DO WHILE nLine <= LEN(::aLines)
        cLine := ::aLines[nLine]
        
        // Pular linhas vazias e comentários
        IF ::IsEmptyLine(cLine) .OR. ::IsComment(cLine)
            nLine++
            LOOP
        ENDIF
        
        nCurrentIndent := ::GetIndentLevel(cLine)
        
        // Se o nível de indentação for menor, voltar
        IF nCurrentIndent < nLevel
            EXIT
        ENDIF
        
        // Se for item de array
        IF ::IsArrayItem(cLine)
            lIsArray := .T.
            cCleanLine := ALLTRIM(SUBSTR(cLine, nCurrentIndent * LEN(::cIndent) + 1))
            cValue := ::CleanValue(SUBSTR(cCleanLine, 3)) // Remove "- "
            
            AADD(aArray, cValue)
            nLine++
            LOOP
        ENDIF
        
        // Processar linha chave:valor
        cCleanLine := ALLTRIM(SUBSTR(cLine, nCurrentIndent * LEN(::cIndent) + 1))
        aParts := hb_ATokens(cCleanLine, ":")
        
        IF LEN(aParts) >= 2
            cKey := ALLTRIM(aParts[1])
            cValue := ::CleanValue(ALLTRIM(SUBSTR(cCleanLine, LEN(cKey) + 2)))
            
            // Verificar se o próximo nível é um sub-objeto
            IF nLine + 1 <= LEN(::aLines)
                cNextLine := ::aLines[nLine + 1]
                nNextIndent := ::GetIndentLevel(cNextLine)
                
                IF nNextIndent > nCurrentIndent .AND. !::IsArrayItem(cNextLine)
                    // É um sub-objeto
                    hNode[cKey] := ::ParseNode(nLine + 1, nNextIndent)
                    
                    // Avançar linhas processadas
                    DO WHILE nLine <= LEN(::aLines)
                        nLine++
                        IF nLine > LEN(::aLines) .OR. ::GetIndentLevel(::aLines[nLine]) <= nCurrentIndent
                            EXIT
                        ENDIF
                    ENDDO
                    LOOP
                ELSEIF nNextIndent > nCurrentIndent .AND. ::IsArrayItem(cNextLine)
                    // É um array
                    hNode[cKey] := ::ParseNode(nLine + 1, nNextIndent)
                    
                    // Avançar linhas processadas
                    DO WHILE nLine <= LEN(::aLines)
                        nLine++
                        IF nLine > LEN(::aLines) .OR. ::GetIndentLevel(::aLines[nLine]) <= nCurrentIndent
                            EXIT
                        ENDIF
                    ENDDO
                    LOOP
                ELSE
                    // Valor simples
                    hNode[cKey] := cValue
                ENDIF
            ELSE
                // Última linha, valor simples
                hNode[cKey] := cValue
            ENDIF
        ENDIF
        
        nLine++
    ENDDO
    
    // Se era um array, retornar array
    IF lIsArray
        RETURN aArray
    ENDIF
    
RETURN hNode

METHOD GetIndentLevel(cLine) CLASS YAMLParser
    LOCAL nSpaces := 0
    LOCAL nLen := LEN(cLine)
    LOCAL nPos := 1
    
    DO WHILE nPos <= nLen .AND. SUBSTR(cLine, nPos, 1) == " "
        nSpaces++
        nPos++
    ENDDO
    
RETURN INT(nSpaces / LEN(::cIndent))

METHOD IsArrayItem(cLine) CLASS YAMLParser
    LOCAL cTrimmed := LTRIM(cLine)
RETURN LEFT(cTrimmed, 1) == "-"

METHOD IsComment(cLine) CLASS YAMLParser
    LOCAL cTrimmed := LTRIM(cLine)
RETURN LEFT(cTrimmed, 1) == "#"

METHOD IsEmptyLine(cLine) CLASS YAMLParser
RETURN EMPTY(ALLTRIM(cLine))

METHOD CleanValue(cValue) CLASS YAMLParser
    LOCAL cClean := ALLTRIM(cValue)
    
    // Remover aspas se existirem
    IF LEFT(cClean, 1) $ "'" + '"' .AND. RIGHT(cClean, 1) $ "'" + '"'
        cClean := SUBSTR(cClean, 2, LEN(cClean) - 2)
    ENDIF
    
RETURN cClean

METHOD ToJSON(hData, nIndent) CLASS YAMLParser
    LOCAL cJSON := ""
    LOCAL cKey, xValue
    LOCAL nCount := 0
    LOCAL cIndent := SPACE(nIndent)
    LOCAL cInnerIndent := SPACE(nIndent + 4)
    
    hb_default(@nIndent, 0)
    
    IF HB_ISARRAY(hData)
        cJSON += "[" + hb_eol()
        FOR EACH xValue IN hData
            nCount++
            IF HB_ISSTRING(xValue)
                cJSON += cInnerIndent + '"' + xValue + '"'
            ELSEIF HB_ISHASH(xValue)
                cJSON += ::ToJSON(xValue, nIndent + 4)
            ENDIF
            
            IF nCount < LEN(hData)
                cJSON += ","
            ENDIF
            cJSON += hb_eol()
        NEXT
        cJSON += cIndent + "]"
    ELSEIF HB_ISHASH(hData)
        cJSON += cIndent + "{" + hb_eol()
        nCount := 0
        FOR EACH cKey, xValue IN hData
            nCount++
            cJSON += cInnerIndent + '"' + cKey + '": '
            
            IF HB_ISSTRING(xValue)
                cJSON += '"' + xValue + '"'
            ELSEIF HB_ISNUMERIC(xValue)
                cJSON += hb_ntos(xValue)
            ELSEIF HB_ISLOGICAL(xValue)
                cJSON += IF(xValue, "true", "false")
            ELSEIF HB_ISHASH(xValue) .OR. HB_ISARRAY(xValue)
                cJSON += ::ToJSON(xValue, nIndent + 4)
            ELSE
                cJSON += '""'
            ENDIF
            
            IF nCount < LEN(hData)
                cJSON += ","
            ENDIF
            cJSON += hb_eol()
        NEXT
        cJSON += cIndent + "}"
    ENDIF
    
RETURN cJSON

METHOD ToCSV(hData) CLASS YAMLParser
    LOCAL cCSV := ""
    LOCAL cKey, xValue
    LOCAL aAllData := {}
    
    // Função recursiva para achatar os dados
    ::FlattenHash(hData, "", @aAllData)
    
    // Cabeçalho
    cCSV += "Key,Value,Type" + hb_eol()
    
    // Dados
    FOR EACH xValue IN aAllData
        cCSV += xValue[1] + "," + xValue[2] + "," + xValue[3] + hb_eol()
    NEXT
    
RETURN cCSV

METHOD FlattenHash(hData, cParentKey, aResult) CLASS YAMLParser
    LOCAL cKey, xValue
    LOCAL cFullKey
    
    FOR EACH cKey, xValue IN hData
        cFullKey := IF(EMPTY(cParentKey), cKey, cParentKey + "." + cKey)
        
        IF HB_ISSTRING(xValue)
            AADD(aResult, { cFullKey, xValue, "string" })
        ELSEIF HB_ISNUMERIC(xValue)
            AADD(aResult, { cFullKey, hb_ntos(xValue), "number" })
        ELSEIF HB_ISLOGICAL(xValue)
            AADD(aResult, { cFullKey, IF(xValue, "true", "false"), "boolean" })
        ELSEIF HB_ISARRAY(xValue)
            AADD(aResult, { cFullKey, "Array[" + hb_ntos(LEN(xValue)) + "]", "array" })
            // Processar itens do array
            AEVAL(xValue, {|v, i| ::FlattenArrayItem(v, cFullKey + "[" + hb_ntos(i) + "]", @aResult) })
        ELSEIF HB_ISHASH(xValue)
            AADD(aResult, { cFullKey, "Object", "object" })
            ::FlattenHash(xValue, cFullKey, @aResult)
        ENDIF
    NEXT
    
RETURN NIL

METHOD FlattenArrayItem(xItem, cParentKey, aResult) CLASS YAMLParser
    IF HB_ISSTRING(xItem)
        AADD(aResult, { cParentKey, xItem, "string" })
    ELSEIF HB_ISHASH(xItem)
        ::FlattenHash(xItem, cParentKey, @aResult)
    ENDIF
    
RETURN NIL

METHOD DisplayHash(hData, cPrefix) CLASS YAMLParser
    LOCAL cKey, xValue
    
    hb_default(@cPrefix, "")
    
    FOR EACH cKey, xValue IN hData
        IF HB_ISSTRING(xValue)
            ? cPrefix + cKey + " => " + xValue
        ELSEIF HB_ISARRAY(xValue)
            ? cPrefix + cKey + " => Array[" + hb_ntos(LEN(xValue)) + "]"
            FOR EACH xValue IN xValue
                ? cPrefix + "  - " + xValue
            NEXT
        ELSEIF HB_ISHASH(xValue)
            ? cPrefix + cKey + " => Object"
            ::DisplayHash(xValue, cPrefix + "  ")
        ENDIF
    NEXT
    
RETURN NIL

METHOD SaveToFile(hData, cBaseName) CLASS YAMLParser
    LOCAL cJSON, cCSV
    
    // Salvar JSON
    cJSON := ::ToJSON(hData)
    hb_MemoWrit(cBaseName + ".json", cJSON)
    ? "JSON salvo em: " + cBaseName + ".json"
    
    // Salvar CSV
    cCSV := ::ToCSV(hData)
    hb_MemoWrit(cBaseName + ".csv", cCSV)
    ? "CSV salvo em: " + cBaseName + ".csv"
    
    // Salvar dados em formato Harbour
    hb_MemoWrit(cBaseName + ".dat", hb_ValToExp(hData))
    ? "Dados Harbour salvo em: " + cBaseName + ".dat"
    
RETURN NIL