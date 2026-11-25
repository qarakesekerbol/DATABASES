-- Laboratory Work 9: Stored Procedures and User-Defined Functions
-- Full Name: Zheksembaev Erbol | Student ID: 25B031261

-- ======================================================================
-- Part 1: Database Setup (CityBike)
-- ======================================================================

DROP TABLE IF EXISTS rentals, bikes, members, stations CASCADE;

-- Create table: stations
CREATE TABLE stations (
    station_id   INT PRIMARY KEY,
    station_name VARCHAR(50) NOT NULL,
    city         VARCHAR(40) NOT NULL,
    capacity     INT NOT NULL
);
-- Create table: bikes
CREATE TABLE bikes (
    bike_id    INT PRIMARY KEY,
    model      VARCHAR(50) NOT NULL,
    station_id INT REFERENCES stations(station_id),
    daily_rate NUMERIC(8,2) NOT NULL
);
-- Create table: members
CREATE TABLE members (
    member_id INT PRIMARY KEY,
    full_name VARCHAR(60) NOT NULL,
    city      VARCHAR(40) NOT NULL,
    joined_on DATE NOT NULL
);
-- Create table: rentals
CREATE TABLE rentals (
    rental_id  INT PRIMARY KEY,
    member_id  INT REFERENCES members(member_id),
    bike_id    INT REFERENCES bikes(bike_id),
    start_date DATE NOT NULL,
    end_date   DATE,
    fee        NUMERIC(8,2)
);

-- Load the sample data
INSERT INTO stations VALUES
    (10, 'Central Park', 'Almaty', 4),
    (20, 'Riverside', 'Almaty', 3),
    (30, 'Expo Gate', 'Astana', 5),
    (40, 'Old Town', 'Shymkent', 2),
    (50, 'Depot', 'Astana', 0);

INSERT INTO bikes VALUES
    (101, 'City Cruiser', 10, 4.50),
    (102, 'City Cruiser', 10, 4.50),
    (103, 'Mountain X', 20, 7.00),
    (104, 'Mountain X', 30, 7.00),
    (105, 'Road Sprint', 30, 9.25),
    (106, 'Folding Mini', 40, 3.75),
    (107, 'Cargo Hauler', 20, 12.00),
    (108, 'Road Sprint', 10, 9.25);

INSERT INTO members VALUES
    (1, 'Aisha Nurlanova', 'Almaty', DATE '2023-03-14'),
    (2, 'Daniyar Serik', 'Almaty', DATE '2023-07-02'),
    (3, 'Marta Kowalski', 'Astana', DATE '2024-01-20'),
    (4, 'Chen Wei', 'Astana', DATE '2024-05-11'),
    (5, 'Omar Haddad', 'Shymkent', DATE '2024-09-30'),
    (6, 'Elena Petrova', 'Almaty', DATE '2025-02-05');

INSERT INTO rentals VALUES
    ( 1, 1, 101, DATE '2024-04-05', DATE '2024-04-08', 13.50),
    ( 2, 1, 103, DATE '2024-06-11', DATE '2024-06-16', 35.00),
    ( 3, 1, 108, DATE '2025-02-02', DATE '2025-02-04', 18.50),
    ( 4, 1, 102, DATE '2025-05-20', DATE '2025-05-27', 31.50),
    ( 5, 2, 101, DATE '2024-05-01', DATE '2024-05-02', 4.50),
    ( 6, 2, 107, DATE '2024-11-15', DATE '2024-11-19', 48.00),
    ( 7, 2, 107, DATE '2025-03-08', DATE '2025-03-14', 72.00),
    ( 8, 3, 104, DATE '2024-02-14', DATE '2024-02-18', 28.00),
    ( 9, 3, 105, DATE '2024-08-03', DATE '2024-08-06', 27.75),
    (10, 3, 104, DATE '2025-01-09', DATE '2025-01-10', 7.00),
    (11, 3, 105, DATE '2025-06-01', DATE '2025-06-09', 74.00),
    (12, 4, 104, DATE '2024-07-19', DATE '2024-07-21', 14.00),
    (13, 4, 105, DATE '2025-04-12', DATE '2025-04-15', 27.75),
    (14, 4, 103, DATE '2025-07-23', DATE '2025-07-29', 42.00),
    (15, 5, 106, DATE '2024-10-05', DATE '2024-10-12', 26.25),
    (16, 5, 106, DATE '2025-01-18', DATE '2025-01-20', 7.50),
    (17, 5, 106, DATE '2025-08-14', DATE '2025-08-21', 26.25),
    (18, 2, 102, DATE '2025-09-02', DATE '2025-09-05', 13.50),
    (19, 1, 101, DATE '2025-10-10', NULL, NULL),
    (20, 4, 108, DATE '2024-12-28', DATE '2025-01-03', 55.50),
    (21, 3, 103, DATE '2025-02-26', DATE '2025-03-02', 28.00),
    (22, 5, 104, DATE '2025-05-05', DATE '2025-05-08', 21.00);

-- Verify the setup
SELECT (SELECT COUNT(*) FROM stations) AS stations,
       (SELECT COUNT(*) FROM bikes)    AS bikes,
       (SELECT COUNT(*) FROM members)  AS members,
       (SELECT COUNT(*) FROM rentals)  AS rentals;

-- ======================================================================
-- PART 2: YOUR FIRST FUNCTION
-- ======================================================================

-- Worked example
CREATE OR REPLACE FUNCTION inc(val INTEGER) RETURNS INTEGER AS $$
DECLARE
    result INTEGER;
BEGIN
    result := val + 1;
    RETURN result;
END; $$
LANGUAGE plpgsql;

SELECT inc(10);

-- Exercise 2.1: A function over one row
CREATE OR REPLACE FUNCTION rental_days(p_rental_id INT) RETURNS INT AS $$
DECLARE
    v_start DATE;
    v_end   DATE;
BEGIN
    SELECT start_date, end_date
    INTO v_start, v_end
    FROM rentals
    WHERE rental_id = p_rental_id;

    RETURN v_end - v_start;
END; $$
LANGUAGE plpgsql;

SELECT rental_days(2);    -- rental 2 ran from 2024-06-11 to 2024-06-16
SELECT rental_days(11);
SELECT rental_days(19) AS open_rental, rental_days(999) AS missing_rental;

-- Answer: rental_days(19) returns NULL and rental_days(999) returns NULL, but for
-- different reasons. Rental 19 exists but is still open: its end_date is NULL, so NULL -
-- start_date is NULL. Rental 999 does not exist: SELECT ... INTO finds no row, so v_start
-- and v_end stay NULL, and NULL - NULL is NULL. No error is raised in either case (unless
-- STRICT is used). So the two NULLs do not mean the same thing.

-- Exercise 2.2: A function over many rows
CREATE OR REPLACE FUNCTION member_rental_count(p_member_id INT) RETURNS INT AS $$
DECLARE
    v_count INT;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM rentals
    WHERE member_id = p_member_id;

    RETURN v_count;
END; $$
LANGUAGE plpgsql;

SELECT member_rental_count(1) AS member_1,
       member_rental_count(5) AS member_5,
       member_rental_count(6) AS member_6,
       member_rental_count(99) AS member_99;

-- Answer: COUNT(*) is an aggregate function, and an aggregate query without GROUP BY
-- always returns exactly one row, even when no rows match the WHERE condition. COUNT over
-- zero rows is defined as 0, not NULL. Member 6 exists but has no rentals, and member 99
-- does not exist at all; in both cases the WHERE clause matches no rows, so the count is
-- 0. COUNT(*) cannot tell these two cases apart (SUM, AVG or MAX would return NULL for
-- zero rows).

-- Exercise 2.3: Returning text
CREATE OR REPLACE FUNCTION station_city(p_station_id INT) RETURNS VARCHAR AS $$
DECLARE
    v_city VARCHAR;
BEGIN
    SELECT city INTO v_city
    FROM stations
    WHERE station_id = p_station_id;

    RETURN v_city;
END; $$
LANGUAGE plpgsql;

SELECT station_city(30) AS station_30, station_city(77) AS station_77;

-- Answer: Station 30 gives Astana. Station 77 does not exist, so the SELECT ... INTO finds
-- no row and the function returns NULL.

-- Exercise 2.4: Using a function inside a query
SELECT rental_id, member_id, rental_days(rental_id) AS days
FROM rentals
WHERE rental_days(rental_id) > 4
ORDER BY days DESC, rental_id;

-- Answer: Only rentals with more than four days are listed (8 rows), longest first;
-- rental_id is used as a tie-breaker. The function is called in both WHERE and SELECT, so
-- it runs twice per row; this is fine for a small table.

-- ======================================================================
-- PART 3: PARAMETER MODES
-- ======================================================================

-- Exercise 3.1: IN parameters
CREATE OR REPLACE FUNCTION fee_with_discount(p_fee NUMERIC, p_percent NUMERIC)
RETURNS NUMERIC AS $$
BEGIN
    RETURN ROUND(p_fee * (100 - p_percent) / 100, 2);
END; $$
LANGUAGE plpgsql;

SELECT fee_with_discount(74.00, 15);   -- 62.90

-- Answer: The result is 62.90 (74.00 minus 15 percent), as expected.

-- Exercise 3.2: OUT parameters
CREATE OR REPLACE FUNCTION member_stats(
    p_member_id INT,
    OUT rental_cnt INT,
    OUT total_fee NUMERIC,
    OUT last_start DATE)
AS $$
BEGIN
    SELECT COUNT(*), COALESCE(SUM(fee), 0), MAX(start_date)
    INTO rental_cnt, total_fee, last_start
    FROM rentals
    WHERE member_id = p_member_id;
END; $$
LANGUAGE plpgsql;

SELECT member_stats(3);

SELECT * FROM member_stats(3);

SELECT * FROM member_stats(6);

-- Answer: SELECT member_stats(3) returns one column that contains the three OUT values
-- packed into a single composite value, (5,164.75,2025-06-01). SELECT * FROM
-- member_stats(3) expands the OUT parameters into three separate, named columns
-- (rental_cnt, total_fee, last_start). Inside a larger query the FROM form is the one to
-- use (also with JOIN or LATERAL), because the columns can then be selected, filtered,
-- sorted and joined individually. For member 6 the function returns 0 rentals, a total fee
-- of 0 (COALESCE) and NULL as the last start date (MAX of no rows is NULL).

-- Exercise 3.3: INOUT parameters
CREATE OR REPLACE FUNCTION apply_late_fee(INOUT p_fee NUMERIC)
AS $$
BEGIN
    p_fee := p_fee + 5.00;
END; $$
LANGUAGE plpgsql;

-- Fee of rental 1 is 13.50
SELECT * FROM apply_late_fee((SELECT fee FROM rentals WHERE rental_id = 1));

-- Answer: An INOUT parameter is both an input and an output. When the function ends,
-- PostgreSQL returns the final values of all INOUT and OUT parameters as the result, and
-- the return type is taken from them (here NUMERIC). That is why no RETURNS clause and no
-- RETURN statement are needed. For rental 1 (fee 13.50) the result is 18.50.

-- Exercise 3.4: VARIADIC parameters
CREATE OR REPLACE FUNCTION fee_summary(
    VARIADIC p_fees NUMERIC[],
    OUT total NUMERIC,
    OUT average NUMERIC,
    OUT largest NUMERIC)
AS $$
BEGIN
    SELECT SUM(p_fees[i]), ROUND(AVG(p_fees[i]), 2), MAX(p_fees[i])
    INTO total, average, largest
    FROM generate_subscripts(p_fees, 1) g(i);
END; $$
LANGUAGE plpgsql;

SELECT * FROM fee_summary(13.50, 35.00, 18.50, 31.50);

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- SELECT * FROM fee_summary();
-- Error message:
-- ERROR:  function fee_summary() does not exist
-- LINE 1: SELECT * FROM fee_summary();
--                       ^
-- HINT:  No function matches the given name and argument types. You might need to add explicit type casts.

-- Answer: Calling fee_summary() with no arguments fails with: ERROR: function
-- fee_summary() does not exist (HINT: No function matches the given name and argument
-- types.). A VARIADIC parameter without a default value needs at least one value; the call
-- would be allowed if the parameter were declared with DEFAULT '{}'. A VARIADIC parameter
-- must be the last one because it collects all remaining arguments into an array. If
-- another parameter came after it, PostgreSQL could not tell where the variadic arguments
-- end and the next parameter begins, for example in f(1, 2, 3) with f(VARIADIC nums INT[],
-- b INT). PostgreSQL refuses to create such a function: ERROR: VARIADIC parameter must be
-- the last input parameter.

-- Exercise 3.5: Choosing a mode
-- Answer: (a) The id of the row to look up: IN (the default), because it is a read-only
-- input. (b) A running balance that the caller passes in and expects back updated: INOUT,
-- because the same parameter carries the value in and the new value out. (c) A list of
-- station ids of unknown length: VARIADIC (for example VARIADIC p_ids INT[]), because it
-- collects any number of values of the same type into one array. (d) Two statistics
-- returned together from one pass over a table: OUT parameters (or RETURNS TABLE), because
-- each statistic becomes its own output column of a single result row.

-- ======================================================================
-- PART 4: DEFAULT VALUES AND FUNCTION OVERLOADING
-- ======================================================================

-- Exercise 4.1: A function with one parameter
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT) RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO v_total
    FROM rentals
    WHERE member_id = p_member_id;

    RETURN v_total;
END; $$
LANGUAGE plpgsql;

SELECT total_fees(1) AS member_1, total_fees(6) AS member_6;

-- Answer: total_fees(1) returns 98.50 and total_fees(6) returns 0, because COALESCE
-- replaces the NULL sum of a member without rentals. Rental 19 is open and has a NULL fee,
-- which SUM ignores.

-- Exercise 4.2: Overloading the name
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT, p_from_date DATE)
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO v_total
    FROM rentals
    WHERE member_id = p_member_id
      AND start_date >= p_from_date;

    RETURN v_total;
END; $$
LANGUAGE plpgsql;

SELECT total_fees(1, DATE '2024-01-01');
SELECT total_fees(1, DATE '2025-01-01');

-- List both versions (equivalent to \df total_fees)
SELECT proname, pg_get_function_identity_arguments(oid) AS signature
FROM pg_proc
WHERE proname = 'total_fees'
ORDER BY 2;

-- Answer: Both versions exist side by side. total_fees(1, DATE '2024-01-01') returns 98.50
-- (all fees) and total_fees(1, DATE '2025-01-01') returns 50.00 (rentals 3 and 4 only).
-- The query on pg_proc shows two functions with the same name and different signatures:
-- (integer) and (integer, date).

-- Exercise 4.3: Giving a parameter a default value
CREATE OR REPLACE FUNCTION total_fees(p_member_id INT,
                                      p_from_date DATE DEFAULT DATE '2025-01-01')
RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(fee), 0) INTO v_total
    FROM rentals
    WHERE member_id = p_member_id
      AND start_date >= p_from_date;

    RETURN v_total;
END; $$
LANGUAGE plpgsql;

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- SELECT total_fees(1);
-- Error message:
-- ERROR:  function total_fees(integer) is not unique
-- LINE 1: SELECT total_fees(1);
--                ^
-- HINT:  Could not choose a best candidate function. You might need to add explicit type casts.

-- Answer: Exact error message: ERROR: function total_fees(integer) is not unique. Hint:
-- Could not choose a best candidate function. You might need to add explicit type casts.
-- Explanation: the CREATE OR REPLACE statement had the same signature, total_fees(integer,
-- date), so it replaced that function; the one-parameter function total_fees(integer)
-- still exists. The call total_fees(1) now matches both: the one-parameter function
-- exactly, and the two-parameter function through its default value. Both candidates
-- accept an integer in the first position, so neither is better, and PostgreSQL cannot
-- choose between them.

-- Exercise 4.4: Resolving the ambiguity
DROP FUNCTION total_fees(INTEGER);

SELECT total_fees(1);

-- For comparison: what the dropped one-argument version would have returned
SELECT total_fees(1, DATE '2024-01-01') AS all_fees_of_member_1;

-- Answer: After the one-argument version is dropped, the call is answered by the two-
-- parameter function with its default date 2025-01-01, and it returns 50.00 (rentals 3 and
-- 4: 18.50 + 31.50; the open rental 19 has no fee). Dropping the other version instead
-- (the two-parameter one) would not have given the same answer: the remaining one-argument
-- function sums all fees and returns 98.50, as the extra query shows.

-- Exercise 4.5: Overloading on type, not just on count
CREATE OR REPLACE FUNCTION total_fees(p_member_name VARCHAR) RETURNS NUMERIC AS $$
DECLARE
    v_total NUMERIC;
BEGIN
    SELECT COALESCE(SUM(r.fee), 0) INTO v_total
    FROM rentals r
    JOIN members m ON m.member_id = r.member_id
    WHERE m.full_name = p_member_name;

    RETURN v_total;
END; $$
LANGUAGE plpgsql;

SELECT total_fees('Aisha Nurlanova');
SELECT total_fees(1);

SELECT proname, pg_get_function_identity_arguments(oid) AS signature
FROM pg_proc
WHERE proname = 'total_fees'
ORDER BY 2;

-- Answer: There is no ambiguity now because the one-argument integer version no longer
-- exists. The remaining functions are total_fees(integer, date DEFAULT ...) and
-- total_fees(varchar). The call total_fees(1) uses an integer, which cannot be implicitly
-- converted to varchar, so only the first function matches. The call total_fees('Aisha
-- Nurlanova') uses a string literal of unknown type, and PostgreSQL prefers the string
-- category for such literals, so the VARCHAR version is chosen. The two calls reach
-- different functions: the name version sums all fees of the member (98.50), while
-- total_fees(1) reaches the id version, which uses its default cut-off date 2025-01-01 and
-- returns only 50.00.

-- ======================================================================
-- PART 5: FUNCTIONS THAT RETURN A TABLE
-- ======================================================================

-- Exercise 5.1: Search by pattern
CREATE OR REPLACE FUNCTION find_bikes(p_pattern VARCHAR)
RETURNS TABLE (found_id INT, found_model VARCHAR, found_rate NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT b.bike_id, b.model, b.daily_rate
    FROM bikes b
    WHERE b.model ILIKE p_pattern
    ORDER BY b.bike_id;
END; $$
LANGUAGE plpgsql;

SELECT * FROM find_bikes('%road%');
SELECT * FROM find_bikes('%Mini');

SELECT find_bikes('%road%');

-- Answer: SELECT find_bikes('%road%') returns a single column called find_bikes whose
-- values are composite rows such as (105,"Road Sprint",9.25), instead of three separate
-- columns. In the SELECT list the function result is not expanded into its columns. With
-- SELECT * FROM find_bikes(...) the function is used as a table source, so its columns
-- found_id, found_model and found_rate are shown separately.

-- Exercise 5.2: A table from a join
CREATE OR REPLACE FUNCTION member_history(p_member_id INT)
RETURNS TABLE (h_rental_id INT, h_model VARCHAR, h_station VARCHAR,
               h_days INT, h_fee NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT r.rental_id, b.model, s.station_name,
           r.end_date - r.start_date, r.fee
    FROM rentals r
    JOIN bikes b ON b.bike_id = r.bike_id
    JOIN stations s ON s.station_id = b.station_id
    WHERE r.member_id = p_member_id
    ORDER BY r.start_date;
END; $$
LANGUAGE plpgsql;

SELECT * FROM member_history(3);

-- Answer: The function returns one row per rental of member 3, ordered by start date. The
-- duration is end_date - start_date, and the station is the station the bike belongs to.

-- Exercise 5.3: When the column names collide
CREATE OR REPLACE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (bike_id INT, model VARCHAR) AS $$
BEGIN
    RETURN QUERY SELECT bike_id, model FROM bikes WHERE station_id = p_station_id;
END; $$ LANGUAGE plpgsql;

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- SELECT * FROM bike_list(10);
-- Error message:
-- ERROR:  column reference "bike_id" is ambiguous
-- LINE 1: SELECT bike_id, model FROM bikes WHERE station_id = p_statio...
--                ^
-- DETAIL:  It could refer to either a PL/pgSQL variable or a table column.
-- QUERY:  SELECT bike_id, model FROM bikes WHERE station_id = p_station_id
-- CONTEXT:  PL/pgSQL function bike_list(integer) line 3 at RETURN QUERY

-- Fix 1: rename the output columns
DROP FUNCTION bike_list(INT);

CREATE OR REPLACE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (out_bike_id INT, out_model VARCHAR) AS $$
BEGIN
    RETURN QUERY SELECT bike_id, model FROM bikes WHERE station_id = p_station_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM bike_list(10);

-- Fix 2: keep the output names, qualify the table columns with an alias
DROP FUNCTION bike_list(INT);

CREATE OR REPLACE FUNCTION bike_list(p_station_id INT)
RETURNS TABLE (bike_id INT, model VARCHAR) AS $$
BEGIN
    RETURN QUERY
    SELECT b.bike_id, b.model
    FROM bikes b
    WHERE b.station_id = p_station_id;
END; $$ LANGUAGE plpgsql;

SELECT * FROM bike_list(10);

-- Answer: Exact error message: ERROR: column reference "bike_id" is ambiguous. Detail: It
-- could refer to either a PL/pgSQL variable or a table column. The CREATE succeeds because
-- PL/pgSQL only checks the syntax when a function is created; the SQL statements inside it
-- are parsed and planned the first time the function runs. At that moment the output
-- columns bike_id and model are already variables of the function, and they clash with the
-- columns of the bikes table. Fix 1 renames the output columns (out_bike_id, out_model).
-- Fix 2 keeps the names and qualifies the table columns with an alias (b.bike_id,
-- b.model). Both versions return the three bikes of station 10.

-- Exercise 5.4: Casting the output
-- Version without casts
CREATE OR REPLACE FUNCTION station_board(p_city VARCHAR)
RETURNS TABLE (s_name VARCHAR, s_bikes INT, s_free INT) AS $$
BEGIN
    RETURN QUERY
    SELECT s.station_name, COUNT(b.bike_id), s.capacity - COUNT(b.bike_id)
    FROM stations s
    LEFT JOIN bikes b ON b.station_id = s.station_id
    WHERE s.city = p_city
    GROUP BY s.station_id, s.station_name, s.capacity
    ORDER BY s.station_id;
END; $$
LANGUAGE plpgsql;

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- SELECT * FROM station_board('Astana');
-- Error message:
-- ERROR:  structure of query does not match function result type
-- DETAIL:  Returned type bigint does not match expected type integer in column 2.
-- CONTEXT:  SQL statement "SELECT s.station_name, COUNT(b.bike_id), s.capacity - COUNT(b.bike_id)
--     FROM stations s
--     LEFT JOIN bikes b ON b.station_id = s.station_id
--     WHERE s.city = p_city
--     GROUP BY s.station_id, s.station_name, s.capacity
--     ORDER BY s.station_id"
-- PL/pgSQL function station_board(character varying) line 3 at RETURN QUERY

-- Fixed version with explicit casts
CREATE OR REPLACE FUNCTION station_board(p_city VARCHAR)
RETURNS TABLE (s_name VARCHAR, s_bikes INT, s_free INT) AS $$
BEGIN
    RETURN QUERY
    SELECT s.station_name,
           COUNT(b.bike_id)::INT,
           (s.capacity - COUNT(b.bike_id))::INT
    FROM stations s
    LEFT JOIN bikes b ON b.station_id = s.station_id
    WHERE s.city = p_city
    GROUP BY s.station_id, s.station_name, s.capacity
    ORDER BY s.station_id;
END; $$
LANGUAGE plpgsql;

SELECT * FROM station_board('Astana');
SELECT * FROM station_board('Almaty');

-- Answer: Exact error message: ERROR: structure of query does not match function result
-- type. Detail: Returned type bigint does not match expected type integer in column 2.
-- COUNT(*) returns BIGINT (and so does capacity - COUNT(*)), while the function declares
-- INT, and RETURN QUERY requires the types to match exactly. The fixed version adds ::INT
-- casts to both numeric columns.

-- ======================================================================
-- PART 6: BLOCK STRUCTURE, DO BLOCKS AND SUBBLOCKS
-- ======================================================================

-- Exercise 6.1: An anonymous block
DO $$
<<rental_report>>
DECLARE
    total_rentals INTEGER := 0;
BEGIN
    SELECT COUNT(*) INTO total_rentals FROM rentals;
    RAISE NOTICE 'The rentals table holds % rows.', total_rentals;
END rental_report $$;

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- -- End label that does not match the label at the top
-- DO $$
-- <<rental_report>>
-- DECLARE
--     total_rentals INTEGER := 0;
-- BEGIN
--     SELECT COUNT(*) INTO total_rentals FROM rentals;
--     RAISE NOTICE 'The rentals table holds % rows.', total_rentals;
-- END wrong_label $$;
-- Error message:
-- ERROR:  end label "wrong_label" differs from block's label "rental_report"
-- LINE 8: END wrong_label $$;
--             ^

-- Answer: If the label after END does not match the label at the top, PostgreSQL reports a
-- syntax error and does not run the block: ERROR: end label "wrong_label" differs from
-- block's label "rental_report". The correct block prints: The rentals table holds 22
-- rows.

-- Exercise 6.2: A subblock and a hidden variable
DO $$
<<rental_report>>
DECLARE
    fee_total NUMERIC;
BEGIN
    SELECT SUM(fee) INTO fee_total FROM rentals;
    RAISE NOTICE '1. Outer value before the subblock: %', fee_total;

    <<recent_block>>
    DECLARE
        fee_total NUMERIC;
    BEGIN
        SELECT SUM(fee) INTO fee_total
        FROM rentals
        WHERE start_date >= DATE '2025-01-01';

        RAISE NOTICE '2. Subblock own value: %', fee_total;
        RAISE NOTICE '3. Outer value reached through its label: %', rental_report.fee_total;
    END recent_block;

    RAISE NOTICE '4. Outer value after the subblock: %', fee_total;
END rental_report $$;

-- Answer: The block prints 621.50 (outer value before the subblock), 369.00 (the
-- subblock's own value), 621.50 (the outer value reached through the label
-- rental_report.fee_total) and 621.50 (the outer value after the subblock). The assignment
-- inside the subblock did not change the outer variable: the subblock declares its own
-- variable with the same name, which hides the outer one only while the subblock runs. A
-- declaration is visible only in the block where it is made (and in blocks nested inside
-- it), and an inner declaration with the same name shadows the outer one.

-- Exercise 6.3: Declarations are local
-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- -- Second subblock tries to read a variable declared in the first subblock
-- DO $$
-- <<rental_report>>
-- DECLARE
--     fee_total NUMERIC;
-- BEGIN
--     SELECT SUM(fee) INTO fee_total FROM rentals;
--
--     <<first_block>>
--     DECLARE
--         recent_total NUMERIC;
--     BEGIN
--         SELECT SUM(fee) INTO recent_total
--         FROM rentals
--         WHERE start_date >= DATE '2025-01-01';
--         RAISE NOTICE 'first_block: recent_total = %', recent_total;
--     END first_block;
--
--     <<second_block>>
--     BEGIN
--         RAISE NOTICE 'second_block: recent_total = %', recent_total;
--     END second_block;
-- END rental_report $$;
-- Error message:
-- ERROR:  column "recent_total" does not exist
-- LINE 1: recent_total
--         ^
-- QUERY:  recent_total
-- CONTEXT:  PL/pgSQL function inline_code_block line 20 at RAISE

-- Declaration moved up into the outer block: both subblocks can see it
DO $$
<<rental_report>>
DECLARE
    fee_total    NUMERIC;
    recent_total NUMERIC;
BEGIN
    SELECT SUM(fee) INTO fee_total FROM rentals;

    <<first_block>>
    BEGIN
        SELECT SUM(fee) INTO recent_total
        FROM rentals
        WHERE start_date >= DATE '2025-01-01';
        RAISE NOTICE 'first_block: recent_total = %', recent_total;
    END first_block;

    <<second_block>>
    BEGIN
        RAISE NOTICE 'second_block: recent_total = %', recent_total;
    END second_block;
END rental_report $$;

-- Answer: The error is: ERROR: column "recent_total" does not exist (the context is the
-- RAISE statement in the second subblock). The variable recent_total was declared inside
-- first_block, so it no longer exists when that subblock has ended. After the declaration
-- is moved up into the outer block, both subblocks can see it and both print 369.00.

-- Exercise 6.4: From a block to a function
CREATE OR REPLACE FUNCTION fee_split(
    p_from_date DATE,
    OUT before_total NUMERIC,
    OUT after_total NUMERIC)
AS $$
BEGIN
    SELECT COALESCE(SUM(fee) FILTER (WHERE start_date <  p_from_date), 0),
           COALESCE(SUM(fee) FILTER (WHERE start_date >= p_from_date), 0)
    INTO before_total, after_total
    FROM rentals;
END; $$
LANGUAGE plpgsql;

SELECT * FROM fee_split(DATE '2025-01-01');

-- The two numbers must add up to the total of the whole table
SELECT before_total + after_total AS split_sum,
       (SELECT SUM(fee) FROM rentals) AS table_total
FROM fee_split(DATE '2025-01-01');

-- Answer: fee_split(DATE '2025-01-01') returns before_total = 252.50 and after_total =
-- 369.00. Their sum is 621.50, which equals the total of all fees in the table (the open
-- rental 19 has a NULL fee, which SUM ignores). The value 369.00 is the same as the
-- subblock value in Exercise 6.2.

-- ======================================================================
-- PART 7: PRACTICAL SCENARIOS
-- ======================================================================

-- Exercise 7.1: Station occupancy
CREATE OR REPLACE FUNCTION station_load(
    p_station_id INT,
    OUT bikes_parked INT,
    OUT capacity_pct NUMERIC)
AS $$
BEGIN
    SELECT COUNT(*) INTO bikes_parked
    FROM bikes
    WHERE station_id = p_station_id;

    -- NULLIF turns a zero capacity into NULL, so there is no division by zero
    SELECT ROUND(100.0 * bikes_parked / NULLIF(capacity, 0), 1)
    INTO capacity_pct
    FROM stations
    WHERE station_id = p_station_id;
END; $$
LANGUAGE plpgsql;

SELECT s.station_id, s.station_name, l.*
FROM stations s, LATERAL station_load(s.station_id) l
ORDER BY s.station_id;

-- Answer: For station 50 (Depot, capacity 0) the function returns 0 bikes and NULL as the
-- percentage. NULLIF(capacity, 0) turns the zero capacity into NULL, so the division gives
-- NULL instead of a division-by-zero error. NULL is the honest answer because a percentage
-- of a zero capacity is undefined; returning 0 would claim that the station is empty but
-- has room, and 100 would claim that it is full. Raising an error would be a bad choice
-- because it would break a report over all stations.

-- Exercise 7.2: Top members, with a default
CREATE OR REPLACE FUNCTION top_members(p_limit INT DEFAULT 3)
RETURNS TABLE (member_name VARCHAR, rentals_cnt INT, total_spent NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT m.full_name,
           COUNT(r.rental_id)::INT,
           COALESCE(SUM(r.fee), 0)
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
    GROUP BY m.member_id, m.full_name
    ORDER BY 3 DESC, 1
    LIMIT p_limit;
END; $$
LANGUAGE plpgsql;

SELECT * FROM top_members();
SELECT * FROM top_members(6);

-- Answer: Aisha Nurlanova has 5 rentals but is ranked fourth, below Daniyar Serik and Chen
-- Wei, who have only 4 rentals each. This is not a bug: the ranking is by the total amount
-- spent, not by the number of rentals. Aisha rented cheaper bikes (mostly City Cruisers at
-- 4.50 per day), and her rental 19 is still open, so it counts as a rental but adds
-- nothing to her total because its fee is NULL. Elena Petrova (no rentals) appears with
-- zeros when the limit is 6.

-- Exercise 7.3: An invoice for an open rental
CREATE OR REPLACE FUNCTION rental_invoice(p_rental_id INT)
RETURNS TABLE (inv_member VARCHAR, inv_model VARCHAR, inv_days INT,
               inv_amount NUMERIC, inv_status VARCHAR) AS $$
BEGIN
    RETURN QUERY
    SELECT m.full_name,
           b.model,
           COALESCE(r.end_date, CURRENT_DATE) - r.start_date,
           ROUND((COALESCE(r.end_date, CURRENT_DATE) - r.start_date) * b.daily_rate, 2),
           (CASE WHEN r.end_date IS NULL THEN 'OPEN' ELSE 'CLOSED' END)::VARCHAR
    FROM rentals r
    JOIN members m ON m.member_id = r.member_id
    JOIN bikes b ON b.bike_id = r.bike_id
    WHERE r.rental_id = p_rental_id;
END; $$
LANGUAGE plpgsql;

SELECT * FROM rental_invoice(11);
SELECT * FROM rental_invoice(19);

-- Check: the calculated amount of rental 11 against the stored fee
SELECT i.inv_amount, r.fee, i.inv_amount = r.fee AS equal
FROM rental_invoice(11) i, rentals r
WHERE r.rental_id = 11;

-- Answer: Yes, for rental 11 the calculated amount equals the stored fee: 8 days x 9.25 =
-- 74.00 (the check query returns true). Rental 19 has no end_date, so it is charged up to
-- CURRENT_DATE. On the day this lab was run (2026-11-25) it is 411 days, 1849.50, status
-- OPEN. The amount grows every day because CURRENT_DATE changes. A function that depends
-- on CURRENT_DATE cannot be IMMUTABLE, because IMMUTABLE promises the same result for the
-- same arguments forever. Since it also reads tables, it should be declared STABLE at best
-- (the result is constant inside one statement).

-- Exercise 7.4: A report per city
CREATE OR REPLACE FUNCTION city_report(p_city VARCHAR)
RETURNS TABLE (r_members INT, r_rentals INT, r_revenue NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT COUNT(DISTINCT m.member_id)::INT,
           COUNT(r.rental_id)::INT,
           COALESCE(SUM(r.fee), 0)
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
    WHERE m.city = p_city;
END; $$
LANGUAGE plpgsql;

-- Overloaded version: the date condition is placed in the ON clause
CREATE OR REPLACE FUNCTION city_report(p_city VARCHAR, p_from_date DATE)
RETURNS TABLE (r_members INT, r_rentals INT, r_revenue NUMERIC) AS $$
BEGIN
    RETURN QUERY
    SELECT COUNT(DISTINCT m.member_id)::INT,
           COUNT(r.rental_id)::INT,
           COALESCE(SUM(r.fee), 0)
    FROM members m
    LEFT JOIN rentals r ON r.member_id = m.member_id
                       AND r.start_date >= p_from_date
    WHERE m.city = p_city;
END; $$
LANGUAGE plpgsql;

SELECT * FROM city_report('Almaty');
SELECT * FROM city_report('Almaty', DATE '2025-01-01');
SELECT * FROM city_report('Shymkent');

-- ON versus WHERE for the date condition (Almaty, from 2025-01-01)
SELECT 'date condition in ON' AS variant,
       COUNT(DISTINCT m.member_id) AS members_cnt,
       COUNT(r.rental_id) AS rentals_cnt
FROM members m
LEFT JOIN rentals r ON r.member_id = m.member_id
                   AND r.start_date >= DATE '2025-01-01'
WHERE m.city = 'Almaty'
UNION ALL
SELECT 'date condition in WHERE',
       COUNT(DISTINCT m.member_id),
       COUNT(r.rental_id)
FROM members m
LEFT JOIN rentals r ON r.member_id = m.member_id
WHERE m.city = 'Almaty'
  AND r.start_date >= DATE '2025-01-01';

-- Answer: The date condition belongs in the ON clause. In the WHERE clause, the rows that
-- the LEFT JOIN adds for members without matching rentals have a NULL start_date, so the
-- WHERE condition removes them and the LEFT JOIN behaves like an inner join. For Almaty
-- from 2025-01-01, the ON version counts 3 members and the WHERE version counts only 2
-- (Elena Petrova disappears). The number of rentals is 5 in both.

-- ======================================================================
-- LAB QUESTIONS (DEMONSTRATIONS)
-- ======================================================================

-- Lab Question 10: CREATE OR REPLACE with changed argument types
-- inc(INTEGER) already exists from the worked example in Part 2
CREATE OR REPLACE FUNCTION inc(val BIGINT) RETURNS BIGINT AS $$
BEGIN
    RETURN val + 1;
END; $$
LANGUAGE plpgsql;

SELECT proname, pg_get_function_identity_arguments(oid) AS signature
FROM pg_proc
WHERE proname = 'inc'
ORDER BY 2;

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- SELECT inc('10');
-- Error message:
-- ERROR:  function inc(unknown) is not unique
-- LINE 1: SELECT inc('10');
--                ^
-- HINT:  Could not choose a best candidate function. You might need to add explicit type casts.

-- Answer: The inc(BIGINT) statement did not replace inc(INTEGER): the pg_proc query shows
-- two functions. A changed argument list creates a new overloaded function, and the old
-- one stays. The extra call SELECT inc('10') shows the kind of problem this causes: ERROR:
-- function inc(unknown) is not unique (it worked before the second version existed).

-- ======================================================================
-- ADDITIONAL CHALLENGES (OPTIONAL)
-- ======================================================================

-- Challenge 1: busiest_station
CREATE OR REPLACE FUNCTION busiest_station(p_from_date DATE DEFAULT DATE '2024-01-01')
RETURNS TABLE (b_station_id INT, b_station_name VARCHAR, b_days INT) AS $$
BEGIN
    -- only closed rentals are counted, so the result does not depend on today's date
    RETURN QUERY
    SELECT s.station_id, s.station_name, SUM(r.end_date - r.start_date)::INT
    FROM rentals r
    JOIN bikes b ON b.bike_id = r.bike_id
    JOIN stations s ON s.station_id = b.station_id
    WHERE r.start_date >= p_from_date
      AND r.end_date IS NOT NULL
    GROUP BY s.station_id, s.station_name
    ORDER BY 3 DESC, 1
    LIMIT 1;
END; $$
LANGUAGE plpgsql;

SELECT * FROM busiest_station();
SELECT * FROM busiest_station(DATE '2025-01-01');

-- Check: rented days per station since 2024-01-01
SELECT s.station_id, s.station_name, SUM(r.end_date - r.start_date) AS rented_days
FROM rentals r
JOIN bikes b ON b.bike_id = r.bike_id
JOIN stations s ON s.station_id = b.station_id
WHERE r.end_date IS NOT NULL
GROUP BY s.station_id, s.station_name
ORDER BY rented_days DESC;

-- Answer: Riverside is the busiest station: 25 rented days since 2024-01-01 (Expo Gate 24,
-- Central Park 22, Old Town 16) and 16 days since 2025-01-01. Only closed rentals are
-- counted, because the open rental 19 would make the result depend on today's date. Ties
-- are resolved by the lower station id.

-- Challenge 2: FOR ... LOOP versus a single SELECT
DO $$
DECLARE
    rec RECORD;
BEGIN
    FOR rec IN
        SELECT m.full_name,
               COUNT(r.rental_id) AS cnt,
               COALESCE(SUM(r.fee), 0) AS spent
        FROM members m
        LEFT JOIN rentals r ON r.member_id = m.member_id
        GROUP BY m.member_id, m.full_name
        ORDER BY m.member_id
    LOOP
        RAISE NOTICE '% made % rentals and spent %', rec.full_name, rec.cnt, rec.spent;
    END LOOP;
END; $$;

-- The equivalent single SELECT statement
SELECT m.full_name,
       COUNT(r.rental_id) AS cnt,
       COALESCE(SUM(r.fee), 0) AS spent
FROM members m
LEFT JOIN rentals r ON r.member_id = m.member_id
GROUP BY m.member_id, m.full_name
ORDER BY m.member_id;

-- Answer: The loop prints one notice per member; the single SELECT returns the same
-- information as a normal result set in one statement. I would ship the SELECT: it is set-
-- based, the planner can optimise it, it is shorter, and its result can be filtered,
-- joined or exported, while notices cannot be used by a query. A loop is justified only
-- when each row needs procedural logic or a side effect.

-- Challenge 3: RAISE EXCEPTION in rental_days()
CREATE OR REPLACE FUNCTION rental_days(p_rental_id INT) RETURNS INT AS $$
DECLARE
    v_start DATE;
    v_end   DATE;
BEGIN
    SELECT start_date, end_date
    INTO v_start, v_end
    FROM rentals
    WHERE rental_id = p_rental_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Rental % does not exist', p_rental_id;
    END IF;

    RETURN v_end - v_start;   -- still NULL for an open rental
END; $$
LANGUAGE plpgsql;

SELECT rental_days(2) AS existing, rental_days(19) AS open_rental;

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- SELECT rental_days(999);
-- Error message:
-- ERROR:  Rental 999 does not exist
-- CONTEXT:  PL/pgSQL function rental_days(integer) line 12 at RAISE

-- The statement below fails on purpose. It is commented out so that the script
-- runs cleanly; the verbatim error message is copied under it.
-- -- Inside a larger query one unknown id stops the whole statement
-- SELECT g AS rental_id, rental_days(g) AS days
-- FROM generate_series(20, 23) g;
-- Error message:
-- ERROR:  Rental 23 does not exist
-- CONTEXT:  PL/pgSQL function rental_days(integer) line 12 at RAISE

-- Answer: With RAISE EXCEPTION, rental_days(999) fails with: ERROR: Rental 999 does not
-- exist, while the open rental 19 still returns NULL (a legitimate state). For a single
-- lookup this is an improvement, because a typo in the id is reported clearly. Inside a
-- large query it is not: one unknown id stops the whole statement (the last block fails at
-- rental 23 and returns no rows), whereas the NULL version lets the query finish and the
-- caller can filter the NULLs. I would keep the NULL version for use inside queries.

-- Challenge 4: fee_report(INT), fee_report(VARCHAR) and fee_report(TEXT)
CREATE OR REPLACE FUNCTION fee_report(p_member_id INT) RETURNS TEXT AS $$
BEGIN
    RETURN 'INT version: ' ||
           (SELECT COALESCE(SUM(fee), 0) FROM rentals WHERE member_id = p_member_id);
END; $$
LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION fee_report(p_member_name VARCHAR) RETURNS TEXT AS $$
BEGIN
    RETURN 'VARCHAR version: ' ||
           (SELECT COALESCE(SUM(r.fee), 0)
            FROM rentals r JOIN members m ON m.member_id = r.member_id
            WHERE m.full_name = p_member_name);
END; $$
LANGUAGE plpgsql;

SELECT fee_report(1);
SELECT fee_report('Aisha Nurlanova');

-- Now try to add the TEXT version
CREATE OR REPLACE FUNCTION fee_report(p_member_name TEXT) RETURNS TEXT AS $$
BEGIN
    RETURN 'TEXT version: ' ||
           (SELECT COALESCE(SUM(r.fee), 0)
            FROM rentals r JOIN members m ON m.member_id = r.member_id
            WHERE m.full_name = p_member_name);
END; $$
LANGUAGE plpgsql;

SELECT proname, pg_get_function_identity_arguments(oid) AS signature
FROM pg_proc
WHERE proname = 'fee_report'
ORDER BY 2;

SELECT fee_report('Aisha Nurlanova')           AS unknown_literal,
       fee_report('Aisha Nurlanova'::VARCHAR)  AS varchar_value,
       fee_report('Aisha Nurlanova'::TEXT)     AS text_value;

-- Answer: Adding fee_report(TEXT) works, because TEXT and VARCHAR are different types, so
-- the signatures differ. The problem appears in calls: a string literal (unknown type) now
-- goes to the TEXT version, because TEXT is the preferred type of the string category,
-- whereas before it went to the VARCHAR version; an explicit ::VARCHAR cast still selects
-- the VARCHAR version. Existing calls therefore silently change the function that is
-- executed. Since VARCHAR and TEXT are practically interchangeable, such overloads are
-- pointless and risky.

-- Challenge 5: CREATE PROCEDURE and CALL
CREATE OR REPLACE PROCEDURE close_rental(p_rental_id INT, p_end_date DATE)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE rentals r
    SET end_date = p_end_date,
        fee = (p_end_date - r.start_date) * b.daily_rate
    FROM bikes b
    WHERE r.rental_id = p_rental_id
      AND b.bike_id = r.bike_id
      AND r.end_date IS NULL;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Rental % is unknown or already closed', p_rental_id;
    END IF;
END; $$;

-- Demonstration inside a transaction that is rolled back (the data stays unchanged)
BEGIN;
CALL close_rental(19, DATE '2025-10-15');
SELECT rental_id, start_date, end_date, fee FROM rentals WHERE rental_id = 19;
ROLLBACK;

SELECT rental_id, start_date, end_date, fee FROM rentals WHERE rental_id = 19;

-- Answer: close_rental(19, DATE '2025-10-15') closed the open rental and calculated the
-- fee as 5 days x 4.50 = 22.50; ROLLBACK then restored the original data. A procedure is
-- started with CALL (it cannot be used inside SELECT) and returns no value except through
-- INOUT parameters. Unlike a function, it can control transactions inside its body (COMMIT
-- and ROLLBACK), for example to commit work in batches. A function always runs inside the
-- transaction of its caller.

-- ======================================================================
-- LAB QUESTIONS
-- ======================================================================

-- 1. What is the difference between a function's name and its signature, and why does
-- PostgreSQL need the signature to drop an overloaded function?
-- Answer: The name is only the identifier, for example total_fees. The signature is the
-- name together with the types of the input arguments, for example total_fees(integer,
-- date). PostgreSQL allows several functions with the same name, so the name alone does
-- not identify one function. When a name is overloaded, DROP FUNCTION total_fees would be
-- ambiguous, so the argument types are needed to say which version to drop (as in Exercise
-- 4.4: DROP FUNCTION total_fees(INTEGER)).

-- 2. Explain the purpose of dollar quoting ($$). Write a short function body that would be
-- awkward to write without it.
-- Answer: The body of a function is a string literal. With ordinary single quotes, every
-- single quote inside the body has to be doubled, which quickly becomes unreadable. Dollar
-- quoting lets the body contain single quotes exactly as written. Example: CREATE FUNCTION
-- status_text(p_open BOOLEAN) RETURNS TEXT AS $$ BEGIN RETURN 'Rental status: ' || CASE
-- WHEN p_open THEN 'OPEN' ELSE 'CLOSED' END; END; $$ LANGUAGE plpgsql; Without $$, the
-- whole body would be wrapped in single quotes and every inner string would need doubled
-- quotes ('' and ''''), which is hard to read and easy to get wrong.

-- 3. When would you choose several OUT parameters over RETURNS TABLE, and when is the
-- reverse true?
-- Answer: Several OUT parameters are the better choice when the function returns exactly
-- one row with a few values (like member_stats or fee_summary): the body only assigns the
-- parameters and no RETURN statement is needed. RETURNS TABLE is the better choice when
-- the function can return zero, one or many rows (like find_bikes or top_members), because
-- rows are sent back with RETURN QUERY.

-- 4. A VARIADIC parameter must be the last one in the parameter list. Explain why, using
-- an example of a call that would otherwise be impossible to resolve.
-- Answer: A VARIADIC parameter collects all remaining arguments into one array, so nothing
-- can come after it. If a function were f(VARIADIC nums INT[], b INT), the call f(1, 2, 3)
-- would be impossible to resolve: PostgreSQL could not know whether 3 is the value of b or
-- the last element of nums. For this reason PostgreSQL rejects the definition with:
-- VARIADIC parameter must be the last input parameter.

-- 5. What is the difference between RETURN and RETURN QUERY?
-- Answer: RETURN expression returns a single value and ends the function immediately.
-- RETURN QUERY appends all rows produced by a query to the result set of a function that
-- returns a table or a set, but it does not end the function: execution continues, more
-- RETURN QUERY statements can follow, and the function finishes when the end of the body
-- (or a plain RETURN) is reached.

-- 6. Why can a function with a DEFAULT parameter make an existing, previously unambiguous
-- call stop working? How would you avoid this in a production database?
-- Answer: A function with a default value can be called with fewer arguments, so it can
-- match calls that were previously answered by another overload. In Exercise 4.3,
-- total_fees(1) matched both total_fees(integer) and total_fees(integer, date DEFAULT
-- ...), so PostgreSQL reported that the call is not unique. To avoid it in production: do
-- not create overloads whose argument lists overlap through defaults, use either one
-- function with defaults or functions with different names, drop the old overload in the
-- same migration, list existing signatures before a change (\df or pg_proc), and test the
-- changes on a copy of the database.

-- 7. Describe what happens to a variable declared in a subblock when the subblock ends.
-- How do you read a shadowed variable of the outer block?
-- Answer: The variable ceases to exist when the subblock ends. It cannot be read from the
-- outer block or from a following subblock (Exercise 6.3), and if it hid an outer variable
-- of the same name, the outer variable is unchanged and visible again (Exercise 6.2). A
-- shadowed outer variable is read by qualifying it with the label of the outer block, for
-- example rental_report.fee_total.

-- 8. Give one advantage and one disadvantage of moving a business rule from the
-- application into a stored function.
-- Answer: Advantage: the rule is defined once and shared by every application that uses
-- the database, so the results are consistent (and the logic runs close to the data, with
-- fewer network round trips). Disadvantage: stored logic is harder to version-control and
-- test than application code, it is written in a database-specific language that does not
-- port to another DBMS, and it puts more CPU load on the database server, which is the
-- hardest part of the system to scale.

-- 9. PL/pgSQL is a trusted language while PL/Python is untrusted. What does that
-- distinction mean in practice, and who is allowed to create functions in each?
-- Answer: A trusted language cannot reach outside the database server (no file system, no
-- network, no operating system access), so it is safe to let ordinary users with the right
-- privileges create functions in it (PL/pgSQL, PL/Perl). An untrusted language (PL/Python,
-- C) can read and write files, use the network and run arbitrary code with the privileges
-- of the server process, so only a superuser may create functions in it.

-- 10. A colleague replaces a function with CREATE OR REPLACE FUNCTION but changes the
-- argument types. What actually happens in the database, and what problem does it cause?
-- Answer: Nothing is replaced. Because a function is identified by its name and argument
-- types, the statement creates a new overloaded function with a different signature, and
-- the old function stays in the database (see the inc(integer) and inc(bigint) example).
-- The old function keeps running for the calls that match it, so the 'fix' may never be
-- applied; two versions with different behaviour exist at the same time; and calls can
-- become ambiguous, for example SELECT inc('10') fails with: function inc(unknown) is not
-- unique. The old version has to be removed with DROP FUNCTION and its full signature.
