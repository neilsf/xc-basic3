' Early exits (RETURN, EXIT FOR/DO, CONTINUE) from SELECT CASE must release the selector
' MONITOR: m c000 c00f

DIM results(16) AS BYTE @ $C000
DIM sp0 AS BYTE
DIM i AS BYTE
DIM n AS BYTE

MEMSET $C000, 16, 0

SUB strsel (k$ AS STRING * 4) STATIC
    SELECT CASE k$
        CASE "" : RETURN
        CASE "a" : n = 1
        CASE ELSE : RETURN
    END SELECT
END SUB

SUB bytesel (b AS BYTE) STATIC
    SELECT CASE b
        CASE 0 : RETURN
        CASE 1 : n = 1
        CASE ELSE : RETURN
    END SELECT
END SUB

FUNCTION fnsel AS BYTE (k$ AS STRING * 4)
    SELECT CASE k$
        CASE "x" : RETURN 7
        CASE ELSE : RETURN 9
    END SELECT
END FUNCTION

' Nested SELECTs, return from the inner one
SUB nested (k$ AS STRING * 4, b AS BYTE) STATIC
    SELECT CASE k$
        CASE "q"
            SELECT CASE b
                CASE 5 : RETURN
            END SELECT
        CASE ELSE
            RETURN
    END SELECT
END SUB

sp0 = PEEK(14)

FOR i = 1 TO 40
    CALL strsel("")
    CALL strsel("zz")
NEXT i
results(0) = PEEK(14) - sp0

FOR i = 1 TO 40
    CALL bytesel(0)
    CALL bytesel(2)
NEXT i
results(1) = 1  ' reached only if the hardware stack stayed balanced

FOR i = 1 TO 40
    results(2) = fnsel("x")
    results(3) = fnsel("y")
NEXT i
results(4) = PEEK(14) - sp0

FOR i = 1 TO 40
    CALL nested("q", 5)
    CALL nested("z", 0)
NEXT i
results(5) = PEEK(14) - sp0

FOR i = 1 TO 40
    SELECT CASE "ab"
        CASE "ab" : EXIT FOR
    END SELECT
NEXT i
results(6) = PEEK(14) - sp0
results(7) = i

n = 0
DO
    n = n + 1
    SELECT CASE "ab"
        CASE "ab"
            IF n < 10 THEN CONTINUE DO
            EXIT DO
    END SELECT
LOOP
results(8) = PEEK(14) - sp0
results(9) = n

results(15) = $55
