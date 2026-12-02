-- =====================================================================
--  LABORATORY WORK №10: SQL Transactions and Isolation Levels
--  DBMS: PostgreSQL 16
--
--  HOW TO RUN
--  PART 0-2 (single session):   psql -U postgres -d labdb -f lab10_full.sql
--  PART 3   (two terminals):    open two psql windows (Terminal 1 / Terminal 2)
--                               and copy the commented steps one by one,
--                               in the order written. Remove the leading "-- ".
-- =====================================================================


-- =====================================================================
-- PART 0. SETUP
-- =====================================================================
DROP TABLE IF EXISTS accounts;
DROP TABLE IF EXISTS products;

CREATE TABLE accounts (
    id      SERIAL PRIMARY KEY,
    name    VARCHAR(100) NOT NULL,
    balance DECIMAL(10, 2) DEFAULT 0.00
);

CREATE TABLE products (
    id      SERIAL PRIMARY KEY,
    shop    VARCHAR(100) NOT NULL,
    product VARCHAR(100) NOT NULL,
    price   DECIMAL(10, 2) NOT NULL
);

INSERT INTO accounts (name, balance) VALUES
    ('Alice', 1000.00),
    ('Bob',    500.00),
    ('Wally',  750.00);

INSERT INTO products (shop, product, price) VALUES
    ('Joe''s Shop', 'Coke',  2.50),
    ('Joe''s Shop', 'Pepsi', 3.00);

-- Helper (not part of the manual): puts both tables back to the initial data.
-- Call it before a task when the manual says "reset".
CREATE OR REPLACE PROCEDURE reset_lab()
LANGUAGE plpgsql
AS $$
BEGIN
    TRUNCATE accounts, products RESTART IDENTITY;
    INSERT INTO accounts (name, balance) VALUES
        ('Alice', 1000.00), ('Bob', 500.00), ('Wally', 750.00);
    INSERT INTO products (shop, product, price) VALUES
        ('Joe''s Shop', 'Coke', 2.50), ('Joe''s Shop', 'Pepsi', 3.00);
END;
$$;

SELECT '=== SETUP: initial data ===' AS step;
SELECT * FROM accounts ORDER BY id;
SELECT * FROM products ORDER BY id;


-- =====================================================================
-- PART 1. TASKS 1-3 (tasks are executed one after another)
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK 1: Basic transaction with COMMIT
-- ---------------------------------------------------------------------
SELECT '=== TASK 1 ===' AS step;

BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
COMMIT;

SELECT * FROM accounts ORDER BY id;

-- a) Alice = 900.00, Bob = 600.00.
-- b) The debit and the credit depend on each other. A transaction makes them
--    atomic: both are applied or none. Otherwise money can disappear/appear.
-- c) Without a transaction a crash between the two UPDATEs leaves Alice
--    debited by 100 and Bob not credited: 100 units are lost, the data is
--    inconsistent. In a transaction the uncommitted first UPDATE is discarded
--    during crash recovery.


-- ---------------------------------------------------------------------
-- TASK 2: ROLLBACK
-- ---------------------------------------------------------------------
SELECT '=== TASK 2 ===' AS step;

BEGIN;
UPDATE accounts SET balance = balance - 500.00 WHERE name = 'Alice';
SELECT * FROM accounts WHERE name = 'Alice';   -- inside the transaction
-- Oops! Wrong amount, let's undo
ROLLBACK;
SELECT * FROM accounts WHERE name = 'Alice';   -- after ROLLBACK

-- a) 400.00 (900 - 500), visible only inside the transaction.
-- b) 900.00, the change was undone.
-- c) Validation fails (insufficient funds / wrong amount), an exception in the
--    application, a failed payment or external service, the user cancels the
--    operation, the DBMS reports a deadlock or serialization failure.


-- ---------------------------------------------------------------------
-- TASK 3: SAVEPOINT
-- ---------------------------------------------------------------------
SELECT '=== TASK 3 ===' AS step;

BEGIN;
UPDATE accounts SET balance = balance - 100.00 WHERE name = 'Alice';
SAVEPOINT my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Bob';
SELECT * FROM accounts ORDER BY id;            -- Bob is credited here (not committed)
-- Oops, should transfer to Wally instead
ROLLBACK TO my_savepoint;
UPDATE accounts SET balance = balance + 100.00 WHERE name = 'Wally';
COMMIT;

SELECT * FROM accounts ORDER BY id;

-- a) Alice = 800.00, Bob = 600.00, Wally = 850.00.
-- b) Bob was credited inside the transaction (700 in this session), but
--    ROLLBACK TO my_savepoint undid it before COMMIT. It was never committed,
--    so nobody else could see it, and in the final state Bob is unchanged.
-- c) A savepoint gives a PARTIAL rollback: the work before it (Alice's debit)
--    is kept, so we do not restart the whole transaction and repeat statements.


-- =====================================================================
-- PART 2. INDEPENDENT EXERCISES 1-2 (single session)
-- =====================================================================

-- ---------------------------------------------------------------------
-- EXERCISE 1: transfer $200 from Bob to Wally only if Bob has enough money
-- ---------------------------------------------------------------------
SELECT '=== EXERCISE 1 ===' AS step;
CALL reset_lab();

CREATE OR REPLACE PROCEDURE transfer_funds(p_from TEXT, p_to TEXT, p_amount NUMERIC)
LANGUAGE plpgsql
AS $$
DECLARE
    v_balance NUMERIC;
BEGIN
    IF p_amount <= 0 THEN
        RAISE EXCEPTION 'Amount must be positive, got %', p_amount;
    END IF;

    -- lock the sender's row so nobody changes the balance meanwhile
    SELECT balance INTO v_balance FROM accounts WHERE name = p_from FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sender account "%" does not exist', p_from;
    END IF;

    IF v_balance < p_amount THEN
        RAISE EXCEPTION 'Insufficient funds: % has %, needs %', p_from, v_balance, p_amount;
    END IF;

    UPDATE accounts SET balance = balance - p_amount WHERE name = p_from;
    UPDATE accounts SET balance = balance + p_amount WHERE name = p_to;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Receiver account "%" does not exist', p_to;
    END IF;
END;
$$;

-- Case 1: enough money -> COMMIT (Bob 300, Wally 950)
BEGIN;
CALL transfer_funds('Bob', 'Wally', 200.00);
COMMIT;
SELECT * FROM accounts ORDER BY id;

-- Case 2: not enough money -> ERROR -> ROLLBACK, balances unchanged
BEGIN;
CALL transfer_funds('Bob', 'Wally', 5000.00);   -- raises "Insufficient funds"
ROLLBACK;
SELECT * FROM accounts ORDER BY id;


-- ---------------------------------------------------------------------
-- EXERCISE 2: several savepoints
-- ---------------------------------------------------------------------
SELECT '=== EXERCISE 2 ===' AS step;
CALL reset_lab();

BEGIN;
INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
SAVEPOINT sp1;
UPDATE products SET price = 5.00 WHERE product = 'Sprite';
SAVEPOINT sp2;
DELETE FROM products WHERE product = 'Sprite';
SELECT * FROM products ORDER BY id;            -- Sprite is gone
ROLLBACK TO sp1;                               -- undoes DELETE and UPDATE
SELECT * FROM products ORDER BY id;            -- Sprite is back, price 4.00
COMMIT;

SELECT * FROM products ORDER BY id;            -- FINAL STATE

-- Final state: Coke 2.50, Pepsi 3.00, Sprite 4.00.
-- ROLLBACK TO sp1 undid the UPDATE and the DELETE (everything after sp1);
-- sp2 no longer exists. The INSERT (before sp1) was kept and committed.

CALL reset_lab();
SELECT '=== PART 1-2 DONE. Continue with PART 3 in TWO terminals ===' AS step;


-- =====================================================================
-- PART 3. TWO-TERMINAL TASKS (copy step by step; remove the leading "-- ")
--         Before each scenario run in Terminal 1:   CALL reset_lab();
--         (make sure no transaction is open in the other terminal)
-- =====================================================================

-- ---------------------------------------------------------------------
-- TASK 4, Scenario A: READ COMMITTED
-- ---------------------------------------------------------------------
-- CALL reset_lab();
--
-- [T1] BEGIN TRANSACTION ISOLATION LEVEL READ COMMITTED;
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- Coke, Pepsi
--
-- [T2] BEGIN;
-- [T2] DELETE FROM products WHERE shop = 'Joe''s Shop';
-- [T2] INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
-- [T2] COMMIT;
--
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- only Fanta 3.50
-- [T1] COMMIT;

-- TASK 4, Scenario B: SERIALIZABLE
-- CALL reset_lab();
--
-- [T1] BEGIN TRANSACTION ISOLATION LEVEL SERIALIZABLE;
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- Coke, Pepsi
--
-- [T2] BEGIN;
-- [T2] DELETE FROM products WHERE shop = 'Joe''s Shop';
-- [T2] INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
-- [T2] COMMIT;
--
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- STILL Coke, Pepsi
-- [T1] COMMIT;
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- now Fanta 3.50

-- a) A: before T2 commits T1 sees Coke 2.50 and Pepsi 3.00; after T2 commits the
--    same transaction sees only Fanta 3.50 (non-repeatable read + phantom).
-- b) B: T1 sees Coke and Pepsi both times (snapshot fixed at its first query).
--    Fanta appears only in a new transaction after T1's COMMIT.
-- c) READ COMMITTED takes a new snapshot for EVERY STATEMENT, so repeated reads
--    can differ. SERIALIZABLE uses ONE snapshot for the WHOLE transaction (it
--    behaves as if it ran alone) but may abort with a serialization failure
--    (SQLSTATE 40001) that the application must retry.


-- ---------------------------------------------------------------------
-- TASK 5: Phantom read with REPEATABLE READ
-- ---------------------------------------------------------------------
-- CALL reset_lab();
--
-- [T1] BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;
-- [T1] SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';   -- 3.00 | 2.50
--
-- [T2] BEGIN;
-- [T2] INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Sprite', 4.00);
-- [T2] COMMIT;
--
-- [T1] SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';   -- 3.00 | 2.50 (same)
-- [T1] COMMIT;
-- [T1] SELECT MAX(price), MIN(price) FROM products WHERE shop = 'Joe''s Shop';   -- 4.00 | 2.50

-- a) NO. In PostgreSQL T1 does not see Sprite until its transaction ends.
-- b) A phantom read: the same query run twice in one transaction returns
--    additional/missing ROWS because another committed transaction inserted or
--    deleted rows matching the WHERE condition.
-- c) By the SQL standard only SERIALIZABLE prevents phantoms. PostgreSQL's
--    REPEATABLE READ uses snapshot isolation and prevents them too.


-- ---------------------------------------------------------------------
-- TASK 6: Dirty read with READ UNCOMMITTED
-- ---------------------------------------------------------------------
-- CALL reset_lab();
-- INSERT INTO products (shop, product, price) VALUES ('Joe''s Shop', 'Fanta', 3.50);
--
-- [T1] BEGIN TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- Fanta 3.50
--
-- [T2] BEGIN;
-- [T2] UPDATE products SET price = 99.99 WHERE product = 'Fanta';   -- do NOT commit
--
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- Fanta is still 3.50 in PostgreSQL
--
-- [T2] ROLLBACK;
--
-- [T1] SELECT * FROM products WHERE shop = 'Joe''s Shop';   -- Fanta 3.50
-- [T1] COMMIT;

-- a) NO, in PostgreSQL READ UNCOMMITTED behaves like READ COMMITTED, so 99.99 is
--    not visible. In a DBMS that really implements it (SQL Server, MySQL) T1
--    would see 99.99 - a price that was never committed and then rolled back.
--    That is a problem: decisions (totals, charges) are made on data that never
--    officially existed.
-- b) A dirty read = reading data changed by another transaction that has NOT yet
--    committed. If that transaction rolls back, the reader used non-existent data.
-- c) It protects against nothing (dirty, non-repeatable and phantom reads are all
--    allowed) and gives little speed benefit. Use only for rough estimates.


-- ---------------------------------------------------------------------
-- EXERCISE 3: two users withdraw $500 from the same account (Wally, 750)
--   Repeat the whole block three times with <LEVEL> =
--   READ COMMITTED, REPEATABLE READ, SERIALIZABLE (CALL reset_lab(); each time)
-- ---------------------------------------------------------------------
-- CALL reset_lab();
--
-- [T1] BEGIN TRANSACTION ISOLATION LEVEL <LEVEL>;
-- [T1] SELECT balance FROM accounts WHERE name = 'Wally';   -- 750 >= 500 -> allowed
--
-- [T2] BEGIN TRANSACTION ISOLATION LEVEL <LEVEL>;
-- [T2] SELECT balance FROM accounts WHERE name = 'Wally';   -- 750 >= 500 -> allowed
--
-- [T1] UPDATE accounts SET balance = balance - 500 WHERE name = 'Wally';
-- [T2] UPDATE accounts SET balance = balance - 500 WHERE name = 'Wally';   -- BLOCKS, waits for T1
-- [T1] COMMIT;                                              -- T2 wakes up here
-- [T2] COMMIT;       -- (if T2 got an error: this COMMIT acts as ROLLBACK)
-- SELECT * FROM accounts WHERE name = 'Wally';
--
-- RESULTS:
--   READ COMMITTED  -> T2 succeeds silently, final balance = -250.00  (overdraft, WRONG)
--   REPEATABLE READ -> T2: ERROR could not serialize access due to concurrent
--                      update (40001); final balance = 250.00  (correct)
--   SERIALIZABLE    -> same error 40001; final balance = 250.00  (correct)
--
-- FIX that works on READ COMMITTED: lock the row when reading it.
-- CALL reset_lab();
-- [T1] BEGIN;
-- [T1] SELECT balance FROM accounts WHERE name = 'Wally' FOR UPDATE;   -- 750
-- [T2] BEGIN;
-- [T2] SELECT balance FROM accounts WHERE name = 'Wally' FOR UPDATE;   -- BLOCKS
-- [T1] UPDATE accounts SET balance = balance - 500 WHERE name = 'Wally';
-- [T1] COMMIT;                                              -- T2 now sees 250 (< 500)
-- [T2] ROLLBACK;     -- the application refuses the second withdrawal; final = 250.00
--
-- Conclusion: check-then-update on READ COMMITTED is unsafe (the check uses a
-- stale value). Use REPEATABLE READ/SERIALIZABLE and retry on 40001, or lock
-- the row with SELECT ... FOR UPDATE.


-- ---------------------------------------------------------------------
-- EXERCISE 4: "Sally sees MAX < MIN"
-- ---------------------------------------------------------------------
-- Setup (run once in Terminal 1):
-- DROP TABLE IF EXISTS sells;
-- CREATE TABLE sells (shop VARCHAR(100), product VARCHAR(100), price DECIMAL(10,2));
-- INSERT INTO sells VALUES ('Joe''s Shop', 'Coke', 2.50), ('Joe''s Shop', 'Pepsi', 3.00);

-- PROBLEM: no transactions (each statement commits by itself)
-- [SALLY] SELECT MAX(price) FROM sells WHERE shop = 'Joe''s Shop';     -- 3.00
-- [JOE]   DELETE FROM sells WHERE shop = 'Joe''s Shop';
-- [SALLY] SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Shop';     -- NULL (empty menu!)
-- [JOE]   INSERT INTO sells VALUES ('Joe''s Shop', 'Fanta', 3.50);
-- [SALLY] SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Shop';     -- 3.50
-- => Sally reports MAX = 3.00 < MIN = 3.50: impossible for one consistent state,
--    because her two queries saw two different states of the table.

-- FIX: Joe changes data in ONE transaction, Sally reads in ONE snapshot.
-- (recreate the sells table first)
-- [SALLY] BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ;           -- or SERIALIZABLE
-- [SALLY] SELECT MAX(price) FROM sells WHERE shop = 'Joe''s Shop';     -- 3.00
-- [JOE]   BEGIN;
-- [JOE]   DELETE FROM sells WHERE shop = 'Joe''s Shop';
-- [JOE]   INSERT INTO sells VALUES ('Joe''s Shop', 'Fanta', 3.50);
-- [JOE]   COMMIT;
-- [SALLY] SELECT MIN(price) FROM sells WHERE shop = 'Joe''s Shop';     -- 2.50 (same snapshot)
-- [SALLY] COMMIT;
-- [SALLY] SELECT MAX(price), MIN(price) FROM sells WHERE shop = 'Joe''s Shop';  -- 3.50 | 3.50
--
-- NOTE: making only Joe transactional is NOT enough: if Sally uses READ COMMITTED
-- with two separate statements, her MIN query takes a new snapshot after Joe's
-- commit and again returns 3.50. A single statement
--   SELECT MAX(price), MIN(price) ...
-- is also consistent, because one statement always uses one snapshot.


-- =====================================================================
-- PART 4. SELF-ASSESSMENT ANSWERS
-- =====================================================================
-- 1. ACID. Atomicity: all or nothing (transfer = debit + credit). Consistency:
--    constraints are preserved, DB moves from one valid state to another.
--    Isolation: concurrent transactions do not see each other's intermediate
--    states. Durability: committed data survives a crash (write-ahead log).
-- 2. COMMIT makes all changes permanent and visible to others; ROLLBACK discards
--    all changes made since BEGIN.
-- 3. SAVEPOINT: when only part of a long transaction failed and earlier work
--    must be kept (e.g. wrong recipient in Task 3).
-- 4. Levels (standard):
--      READ UNCOMMITTED: dirty reads, non-repeatable reads, phantoms allowed
--      READ COMMITTED:   non-repeatable reads, phantoms allowed
--      REPEATABLE READ:  phantoms allowed (but NOT in PostgreSQL)
--      SERIALIZABLE:     nothing allowed
--    (PostgreSQL: READ UNCOMMITTED = READ COMMITTED.)
-- 5. Dirty read = reading uncommitted changes of another transaction; allowed by
--    READ UNCOMMITTED.
-- 6. Non-repeatable read: the same row read twice gives different values because
--    another transaction committed an UPDATE in between. Example: T1 reads
--    Alice = 900; T2 withdraws 100 and commits; T1 reads 800.
-- 7. Phantom read: a repeated query returns a different SET OF ROWS because of
--    committed INSERT/DELETE by another transaction. Prevented by SERIALIZABLE
--    (and, in PostgreSQL, also by REPEATABLE READ).
-- 8. READ COMMITTED has fewer conflicts, no serialization failures/retries and
--    less blocking, so higher throughput; critical spots are protected
--    explicitly (FOR UPDATE, constraints).
-- 9. Transactions group operations atomically; isolation (locks / MVCC snapshots)
--    stops them interfering; constraints are checked, so observers see only
--    valid states (Exercises 3 and 4).
-- 10. Uncommitted changes are lost: during recovery the DBMS uses the log to
--     undo/ignore everything not committed, returning to the last committed state.

-- =====================================================================
-- CONCLUSION
-- Transactions guarantee atomicity of multi-step operations. READ COMMITTED
-- allows changing repeated reads and an overdraft in check-then-update code;
-- REPEATABLE READ / SERIALIZABLE turn the conflict into a retryable error 40001.
-- Both writer (atomic transaction) and reader (one snapshot) must be
-- transactional to avoid anomalies like MAX < MIN. In PostgreSQL READ
-- UNCOMMITTED = READ COMMITTED and REPEATABLE READ also prevents phantoms.
-- =====================================================================
