      *================================================================*
      * ITEMREC  -  INVENTORY ITEM RECORD                              *
      * ONE RECORD PER ROW OF THE ITEMS INDEXED FILE. ITEM-ID IS THE   *
      * RECORD KEY. EQUIVALENT OF: class Item(BaseModel) PLUS THE      *
      * PRIMARY KEY OF THE POSTGRES TABLE WE DID NOT NEED.             *
      * FLAG FIELDS CARRY THE "OPTIONAL AND NOT SENT" STATE (JSON null)*
      *================================================================*
       01  ITEM-RECORD.
           05  ITEM-ID                 PIC 9(9).
           05  ITEM-NAME               PIC X(50).
           05  ITEM-DESC-FLAG          PIC X.
               88  ITEM-DESC-IS-NULL       VALUE "N".
               88  ITEM-DESC-IS-SET        VALUE "Y".
           05  ITEM-DESC               PIC X(512).
           05  ITEM-PRICE              PIC S9(9)V99.
           05  ITEM-TAX-FLAG           PIC X.
               88  ITEM-TAX-IS-NULL        VALUE "N".
               88  ITEM-TAX-IS-SET         VALUE "Y".
           05  ITEM-TAX                PIC S9(9)V99.
