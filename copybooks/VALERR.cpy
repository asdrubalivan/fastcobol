      *================================================================*
      * VALERR  -  ACCUMULATED VALIDATION ERRORS (HTTP 422)            *
      * EQUIVALENT OF: fastapi.exceptions.RequestValidationError       *
      * ONE ENTRY RENDERS AS:                                          *
      *  {"type":VE-TYPE,"loc":[VE-LOC-1,VE-LOC-2],"msg":VE-MSG,       *
      *   "input":VE-INPUT}                                            *
      * VE-INPUT IS RENDERED AS A JSON STRING (S), VERBATIM RAW JSON   *
      * (R) OR THE LITERAL null (N).                                   *
      *================================================================*
       01  VALIDATION-ERRORS.
           05  VE-COUNT                PIC 9(2) COMP.
           05  VE-ENTRY OCCURS 16 TIMES
                        INDEXED BY VE-IDX.
               10  VE-TYPE             PIC X(32).
               10  VE-LOC-1            PIC X(8).
               10  VE-LOC-2            PIC X(32).
               10  VE-MSG              PIC X(128).
               10  VE-INPUT            PIC X(512).
               10  VE-INPUT-KIND       PIC X.
                   88  VE-INPUT-IS-STRING  VALUE "S".
                   88  VE-INPUT-IS-RAW     VALUE "R".
                   88  VE-INPUT-IS-NULL    VALUE "N".
