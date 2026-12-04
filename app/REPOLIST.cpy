      *================================================================*
      * REPOLIST  -  PAGE OF ITEMS RETURNED BY A LIST CALL             *
      * EQUIVALENT OF: session.query(Item).offset(skip).limit(limit)   *
      * RL-ENTRY MUST STAY BYTE-FOR-BYTE THE SAME LAYOUT AS ITEMREC    *
      * (GROUP MOVES BETWEEN THE TWO ARE DONE IN THE REPOSITORY).      *
      * CAPPED AT 100 ROWS: THE JSON BUFFER IS 60000 BYTES, NOT A      *
      * PAGINATION STRATEGY.                                           *
      *================================================================*
       01  REPO-LIST.
           05  RL-COUNT                PIC 9(3) COMP.
           05  RL-ENTRY OCCURS 100 TIMES
                        INDEXED BY RL-IDX.
               10  RL-ITEM-ID          PIC 9(9).
               10  RL-ITEM-NAME        PIC X(50).
               10  RL-ITEM-DESC-FLAG   PIC X.
               10  RL-ITEM-DESC        PIC X(512).
               10  RL-ITEM-PRICE       PIC S9(9)V99.
               10  RL-ITEM-TAX-FLAG    PIC X.
               10  RL-ITEM-TAX         PIC S9(9)V99.
