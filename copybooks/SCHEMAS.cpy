      *================================================================*
      * SCHEMAS  -  BODY MODEL DEFINITIONS                             *
      * EQUIVALENT OF: class Item(BaseModel): name: str ...            *
      * SC-FLD-TYPE IS ONE OF: string integer number boolean           *
      * SC-FLD-MAX-LENGTH = 0 MEANS NO LIMIT (STRINGS ONLY).           *
      *================================================================*
       01  SCHEMA-TABLE.
           05  SC-COUNT                PIC 9(2) COMP.
           05  SC-ENTRY OCCURS 8 TIMES
                        INDEXED BY SC-IDX.
               10  SC-NAME             PIC X(32).
               10  SC-FIELD-COUNT      PIC 9(2) COMP.
               10  SC-FIELD OCCURS 12 TIMES
                            INDEXED BY SC-FLD-IDX.
                   15  SC-FLD-NAME     PIC X(32).
                   15  SC-FLD-TYPE     PIC X(8).
                       88  SC-FLD-IS-STRING    VALUE "string".
                       88  SC-FLD-IS-INTEGER   VALUE "integer".
                       88  SC-FLD-IS-NUMBER    VALUE "number".
                       88  SC-FLD-IS-BOOLEAN   VALUE "boolean".
                   15  SC-FLD-REQUIRED PIC X.
                       88  SC-FLD-IS-REQUIRED  VALUE "Y".
                   15  SC-FLD-MAX-LENGTH PIC 9(4).
