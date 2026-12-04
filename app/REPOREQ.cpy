      *================================================================*
      * REPOREQ  -  REQUEST / RESULT BLOCK FOR ITEM-REPOSITORY         *
      * EQUIVALENT OF: the method you call on the repository (get,     *
      * add, commit, delete). REPO-OP SELECTS THE OPERATION, THE CALLER*
      * FILLS THE KEY/PAGING FIELDS, THE REPOSITORY FILLS REPO-RESULT. *
      *================================================================*
       01  REPO-REQUEST.
           05  REPO-OP                 PIC X(8).
               88  REPO-OP-READ            VALUE "READ".
               88  REPO-OP-CREATE          VALUE "CREATE".
               88  REPO-OP-UPDATE          VALUE "UPDATE".
               88  REPO-OP-DELETE          VALUE "DELETE".
               88  REPO-OP-LIST            VALUE "LIST".
           05  REPO-ITEM-ID            PIC 9(9).
           05  REPO-SKIP               PIC 9(9).
           05  REPO-LIMIT              PIC 9(3).
           05  REPO-RESULT             PIC X.
               88  REPO-OK                 VALUE "Y".
               88  REPO-NOT-FOUND          VALUE "N".
               88  REPO-IO-ERROR           VALUE "E".
